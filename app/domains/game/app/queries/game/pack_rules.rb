module Game
  module PackRules
    Rules = Data.define(:size, :bonus_size, :bank_size, :interval, :regular_odds, :bonus_odds, :reward_odds,
      :epic_or_better_odds, :odds_total, :reward_min_tier, :pixel_size, :pixel_top_odds,
      :daily_mission_size, :daily_mission_odds, :weekly_mission_size, :weekly_mission_odds)

    def self.call
      Rules.new(size: Pack::SIZE, bonus_size: Pack::BONUS_SIZE, bank_size: Pack::BANK_SIZE, interval: Pack::INTERVAL,
        regular_odds: DrawOdds::REGULAR, bonus_odds: DrawOdds::BONUS, reward_odds: DrawOdds::REWARD,
        epic_or_better_odds: DrawOdds::EPIC_OR_BETTER, odds_total: DrawOdds::TOTAL, reward_min_tier: RewardDraw::MIN_TIER,
        pixel_size: Pack::PIXEL_SIZE, pixel_top_odds: PixelOdds.at(DrawOdds::TOTAL),
        daily_mission_size: Pack::DAILY_MISSION_SIZE, daily_mission_odds: DrawOdds::DAILY_MISSION,
        weekly_mission_size: Pack::WEEKLY_MISSION_SIZE, weekly_mission_odds: DrawOdds::WEEKLY_MISSION)
    end
  end
end
