module Game
  class MissionCompletion < ApplicationRecord
    self.table_name = "game_mission_completions"

    UNIQUENESS = :index_game_mission_completions_uniqueness

    scope :of_period, ->(player_id, period_start) { where(player_id:, period_start:) }
    scope :uncollected_since, ->(player_id, date) { where(player_id:, pack_id: nil, period_start: date..) }

    def self.record(player_id:, mission:, period_start:, completed_at:)
      insert({ player_id:, mission:, period_start:, completed_at: }, unique_by: UNIQUENESS).any?
    end

    def self.record_all(completions)
      completions.empty? ? 0 : insert_all(completions, unique_by: UNIQUENESS).length
    end

    def self.waiting(player_id, now)
      uncollected_since(player_id, Missions::Periods.oldest_waiting(now)).order(:period_start, :id).select { it.waiting?(now) }
    end

    def collected? = pack_id.present?

    def period = Missions::Periods.holding(mission, among: Missions::Periods.starting(period_start))

    def waiting?(now) = !collected? && period.present? && period.waiting?(now)
  end
end
