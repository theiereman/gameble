module Game
  class RebalanceServices < ApplicationOperation
    def call(now: Time.current)
      grades = by_player(ServiceGrade.pluck(:player_id, :service, :grade))
      percentiles = by_player(ServiceStanding.pluck(:player_id, :service, :percentile))
      worn = grades.to_h { |player_id, held| [ player_id, Services.worn(held, nil, percentiles.fetch(player_id, {})) ] }

      transaction do
        worn.group_by(&:last).each do |service, players|
          PlayerState.where(player_id: players.map(&:first)).update_all(worn_service: service, services_rebalanced_at: now, updated_at: now)
        end
        worn.values.tally
      end
    end

    def self.done? = PlayerState.where.not(services_rebalanced_at: nil).exists?

    private

    def by_player(rows)
      rows.group_by(&:first).transform_values { |held| held.to_h { |_, service, value| [ service, value ] } }
    end
  end
end
