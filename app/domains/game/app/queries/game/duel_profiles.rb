module Game
  module DuelProfiles
    MOVE_AT = 5

    Stat = Data.define(:name, :value, :percentile, :median_distance, :weekly_percentile) do
      def value? = !value.nil?

      def weekly_move = (percentile - weekly_percentile unless percentile.nil? || weekly_percentile.nil?)

      def moved? = !weekly_move.nil? && weekly_move.abs >= MOVE_AT
    end

    Profile = Data.define(:card_season_id, :stats, :trump_stat, :trump_direction, :computed_at) do
      def stat(name) = stats.find { it.name == name }

      def trump = stat(trump_stat)

      def ranked? = stat(:discovery).value?
    end

    Change = Data.define(:card_season_id, :card_id, :stat, :from, :to) do
      def amount = to - from
    end

    STAT_COLUMNS = DuelStat::STATS.flat_map { %W[#{it}_value #{it}_percentile #{it}_median_distance #{it}_weekly_percentile] }.freeze

    def self.call(card_season_ids)
      DuelStat.where(card_season_id: card_season_ids)
        .pluck(:card_season_id, :trump_stat, :trump_direction, :computed_at, *STAT_COLUMNS)
        .to_h { |card_season_id, trump_stat, trump_direction, computed_at, *values| [ card_season_id, profile(card_season_id, trump_stat, trump_direction, computed_at, values) ] }
    end

    def self.weekly_changes
      columns = DuelStat::STATS.flat_map { [ "game_duel_stats.#{it}_weekly_percentile", "game_duel_stats.#{it}_percentile" ] }
      DuelStat.joins("JOIN catalog_card_seasons ON catalog_card_seasons.id = game_duel_stats.card_season_id")
        .pluck(Arel.sql("game_duel_stats.card_season_id"), Arel.sql("catalog_card_seasons.card_id"), *columns.map { Arel.sql(it) })
        .flat_map do |card_season_id, card_id, *percentiles|
          DuelStat::STATS.zip(percentiles.each_slice(2).to_a).filter_map do |stat, (from, to)|
            Change.new(card_season_id:, card_id:, stat:, from:, to:) unless from.nil? || to.nil?
          end
        end
    end

    def self.profile(card_season_id, trump_stat, trump_direction, computed_at, values)
      stats = DuelStat::STATS.zip(values.each_slice(4)).map do |name, (value, percentile, median_distance, weekly_percentile)|
        Stat.new(name:, value:, percentile:, median_distance:, weekly_percentile:)
      end
      Profile.new(card_season_id:, stats:, trump_stat: trump_stat.to_sym, trump_direction:, computed_at:)
    end
    private_class_method :profile
  end
end
