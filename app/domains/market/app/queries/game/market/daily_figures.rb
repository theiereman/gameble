module Game
  module Market
    module DailyFigures
      ACTIVE_DAYS = 90
      EARNING_KINDS = %w[mint sale commission].freeze

      Figures = Data.define(:created, :destroyed, :forfeited, :active_players, :median_daily_earnings, :top_share_basis_points)

      def self.written?(day) = DailySnapshot.exists?(day:)

      def self.entries_on?(day) = LedgerEntry.where(created_at: period_of(day)).exists?

      def self.circulation_before(cutoff) = LedgerEntry.where(created_at: ...cutoff).sum("available_delta + committed_delta").to_i

      def self.period_of(day)
        from = day.in_time_zone("UTC")
        from...(from + 1.day)
      end

      def self.of(day)
        period = period_of(day)
        entries = LedgerEntry.where(created_at: period)
        Figures.new(
          created: entries.where(kind: "mint").sum(:available_delta),
          destroyed: -entries.where(kind: LedgerEntry::DESTROYED_KINDS).sum(:available_delta),
          forfeited: -entries.where(kind: "forfeit").sum(:available_delta),
          active_players: active_players(period.end, ACTIVE_DAYS.days),
          median_daily_earnings: median_daily_earnings(entries, period),
          top_share_basis_points: top_share_basis_points
        )
      end

      def self.active_players(period_end, length) = Game::PackOpenings.call.where(opened_at: (period_end - length)...period_end).distinct.count(:player_id)

      def self.median_daily_earnings(entries, period)
        active = Game::PackOpenings.call.where(opened_at: period).reselect(:player_id)
        earnings = entries.where(kind: EARNING_KINDS, player_id: active).group(:player_id).sum(:available_delta).values
        Median.of(earnings.select(&:positive?))
      end

      def self.top_share_basis_points
        holding = Wallet.where("available + committed > 0")
        count, total = holding.pick(Arel.sql("COUNT(*)"), Arel.sql("SUM(available + committed)"))
        return if count.zero?

        top = holding.order(Arel.sql("available + committed DESC")).limit(count.ceildiv(100)).pluck(Arel.sql("available + committed")).sum
        (top * 10_000).div(total.to_i)
      end

      private_class_method :period_of, :median_daily_earnings, :top_share_basis_points
    end
  end
end
