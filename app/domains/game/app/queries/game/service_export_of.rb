module Game
  module ServiceExportOf
    GradeRow = Data.define(:service, :grade, :reached_at)
    StandingRow = Data.define(:service, :figure, :percentile, :updated_at)
    SnapshotRow = Data.define(:week_start, :service, :figure, :percentile)
    SeatRow = Data.define(:service, :season_number)
    PromotionNoticeRow = Data.define(:service, :grade, :created_at)
    SeatNoticeRow = Data.define(:season_number, :created_at)
    Result = Data.define(:grades, :standings, :snapshots, :seats, :promotion_notices, :seat_notices, :pioneer_weeks)

    def self.call(player)
      Result.new(
        grades: rows(ServiceGrade, player, GradeRow, :service, :grade, :updated_at, order: %i[service]),
        standings: rows(ServiceStanding, player, StandingRow, :service, :figure, :percentile, :updated_at, order: %i[service]),
        snapshots: rows(ServiceSnapshot, player, SnapshotRow, :week_start, :service, :figure, :percentile, order: %i[week_start service]),
        seats: rows(ServiceSeat, player, SeatRow, :service, :season_number, order: %i[season_number service]),
        promotion_notices: rows(PromotionNotice, player, PromotionNoticeRow, :service, :grade, :created_at, order: %i[created_at service grade]),
        seat_notices: rows(SeatNotice, player, SeatNoticeRow, :season_number, :created_at, order: %i[season_number]),
        pioneer_weeks: WeeklyPioneer.where(player_id: player.id).order(:week_start).pluck(:week_start)
      )
    end

    def self.rows(model, player, row, *columns, order:)
      model.where(player_id: player.id).order(*order).pluck(*columns).map { row.new(*it) }
    end
    private_class_method :rows
  end
end
