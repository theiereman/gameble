module Game
  module FortuneBreakdown
    WELCOME = "welcome".freeze
    VARYING = "pixel".freeze

    CardLine = Data.define(:tier, :count, :each) do
      def total = count * each
    end

    PackLine = Data.define(:kind, :count, :each, :total, :size, :odds, :guaranteed_tier) do
      def card_chances
        odds.to_h.filter_map do |tier, weight|
          points = LuckOdds.points(tier)
          [ weight * 100.0 / DrawOdds::TOTAL, tier, points ] if weight.positive?
        end
      end
    end

    Recipe = Data.define(:odds, :size, :guaranteed_tier)

    RECIPES = {
      "regular" => Recipe.new(odds: DrawOdds::REGULAR, size: Pack::SIZE, guaranteed_tier: nil),
      "bonus" => Recipe.new(odds: DrawOdds::BONUS, size: Pack::BONUS_SIZE, guaranteed_tier: nil),
      "duel" => Recipe.new(odds: DrawOdds::DUEL, size: Pack::DUEL_SIZE, guaranteed_tier: nil),
      "reward" => Recipe.new(odds: DrawOdds::REWARD, size: Pack::SIZE, guaranteed_tier: RewardDraw::MIN_TIER),
      "war" => Recipe.new(odds: DrawOdds::WAR, size: Pack::WAR_SIZE, guaranteed_tier: RewardDraw::MIN_TIER),
      "daily_mission" => Recipe.new(odds: DrawOdds::DAILY_MISSION, size: Pack::DAILY_MISSION_SIZE, guaranteed_tier: nil),
      "weekly_mission" => Recipe.new(odds: DrawOdds::WEEKLY_MISSION, size: Pack::WEEKLY_MISSION_SIZE, guaranteed_tier: RewardDraw::MIN_TIER),
      "referral" => Recipe.new(odds: DrawOdds::REWARD, size: Pack::SIZE, guaranteed_tier: RewardDraw::MIN_TIER),
      WELCOME => Recipe.new(odds: DrawOdds::REGULAR, size: Pack::SIZE, guaranteed_tier: FirstSessionGuarantee::MIN_TIER)
    }.freeze

    Breakdown = Data.define(:card_lines, :pack_lines, :actual, :expected, :spread, :z_score) do
      def difference = actual - expected
      def usual_low = [ expected - spread, 0 ].max
      def usual_high = expected + spread
      def scale = [ actual, expected, 1 ].max
    end

    def self.call(player, standing, now: Time.current)
      Breakdown.new(card_lines: card_lines(standing.cards), pack_lines: pack_lines(player, standing, now),
        actual: standing.actual_points, expected: standing.expected_points, spread: Math.sqrt(standing.variance), z_score: standing.z_score)
    end

    def self.card_lines(cards)
      cards.sort.reverse.map { |tier, count| CardLine.new(tier:, count:, each: LuckOdds.points(tier)) }
    end

    def self.pack_lines(player, standing, now)
      counts = standing.packs.transform_keys(&:to_s)
      welcome = welcome_opened?(player, standing.period, now)
      counts["regular"] -= 1 if welcome
      lines = counts.except(VARYING).filter_map { |kind, count| fixed_line(kind, count, LuckOdds.of(kind)) }
      lines.unshift(fixed_line(WELCOME, 1, LuckOdds.of(:regular_with_guarantee))) if welcome
      return lines if counts.fetch(VARYING, 0).zero?

      lines << PackLine.new(kind: VARYING, count: counts.fetch(VARYING), each: nil, total: standing.expected_points - lines.sum(&:total),
        size: nil, odds: nil, guaranteed_tier: nil)
    end

    def self.fixed_line(kind, count, expectation)
      return unless count.positive?

      PackLine.new(kind:, count:, each: expectation.points, total: expectation.points * count, **RECIPES.fetch(kind).to_h)
    end

    def self.welcome_opened?(player, period, now)
      pack_id = FirstSessionGuarantee.guaranteed_pack_id(player.id)
      return false if pack_id.nil?

      opened = Pack.where(id: pack_id).where.not(opened_at: nil)
      opened = opened.where(opened_at: WeeklyGoal.week_start(now).beginning_of_day..) if period == :week
      opened.exists?
    end

    private_class_method :card_lines, :pack_lines, :fixed_line, :welcome_opened?
  end
end
