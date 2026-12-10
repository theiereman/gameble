module Game
  module FortuneBoard
    PAGE_SIZE = 24

    SORTS = %i[luck capsules].freeze

    Row = Data.define(:rank, :ranked_count, :player, :shown, :index, :privileged, :packs_opened, :rarities) do
      include LuckShare

      def label = FortuneScale.label(index)
    end

    Summary = Data.define(:ranked_count, :active_count, :privileged_count, :packs_opened)

    PACKS = Fortune::PACK_COLUMNS.values.map { "game_fortunes.#{it}" }.join(" + ").freeze

    def self.ranked(period = :week, now: Time.current, sort: :luck)
      numbered = of_period(period, now).ranked
        .select("game_fortunes.*", Arel.sql("ROW_NUMBER() OVER (ORDER BY z_score DESC, player_id ASC) AS luck_rank"))
      board = Fortune.from(numbered, :game_fortunes)
      sort == :capsules ? board.order(Arel.sql("#{PACKS} DESC"), :luck_rank) : board.order(:luck_rank)
    end

    def self.rows(fortunes, ranked_count:, viewer: nil, now: Time.current)
      ids = fortunes.map(&:player_id)
      players = Accounts::PlayerDirectory.call.where(id: ids).index_by(&:id)
      privileged = Privileged.ids(now:)
      friends = viewer ? Friendship.other_ids(viewer.id).to_set : Set.new
      fortunes.map do |fortune|
        player = players.fetch(fortune.player_id)
        Row.new(rank: fortune.luck_rank, ranked_count:, player:, shown: ProfileAccess.visible?(viewer, player, friends:), index: FortuneScale.of(fortune.z_score),
          privileged: privileged.include?(fortune.player_id), packs_opened: fortune.packs_by_kind.values.sum,
          rarities: fortune.cards_by_tier)
      end
    end

    def self.summary(period = :week, now: Time.current)
      ranked = of_period(period, now).ranked
      active = Fortune.week_of(now).ranked.count
      Summary.new(ranked_count: ranked.count, active_count: active, privileged_count: FortuneScale.privileged_count(active),
        packs_opened: ranked.sum(Arel.sql(PACKS)))
    end

    def self.of_period(period, now)
      raise ArgumentError, "unknown period #{period.inspect}" unless FortuneStanding::PERIODS.include?(period)

      Fortune.of_period(period, now)
    end

    private_class_method :of_period
  end
end
