module Game
  class SnapshotServiceStandings < ApplicationOperation
    KEPT_WEEKS = 13

    def call(week_start:)
      transaction do
        copy_standings(week_start)
        copy_thresholds(week_start)
        [ ServiceSnapshot, ServiceThresholdSnapshot ].each { prune(it) }
      end
      week_start
    end

    private

    def copy_standings(week_start)
      standings = ServiceStanding.pluck(:player_id, :service, :figure, :percentile)
      rows = standings.map { |player_id, service, figure, percentile| { week_start:, player_id:, service:, figure:, percentile: } }
      ServiceSnapshot.where(week_start:).where.not(player_id: ServiceStanding.select(:player_id)).delete_all
      ServiceSnapshot.upsert_all(rows, unique_by: [ :player_id, :week_start, :service ]) unless rows.empty?
    end

    def copy_thresholds(week_start)
      rows = ServiceThreshold.pluck(:service, :grade, :value).map { |service, grade, value| { week_start:, service:, grade:, value: } }
      ServiceThresholdSnapshot.upsert_all(rows, unique_by: [ :week_start, :service, :grade ]) unless rows.empty?
    end

    def prune(model)
      oldest_kept = model.distinct.order(week_start: :desc).limit(KEPT_WEEKS).pluck(:week_start).last
      model.where(week_start: ...oldest_kept).delete_all
    end
  end
end
