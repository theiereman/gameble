module Game
  module DailyPixel
    # The odds of the Pixel capsule a correct answer would win now, from the top rarity down, in weights of PackRules' odds total.
    module Reward
      Line = Data.define(:rarity, :weight)

      def self.call(date:, misses:, now: Time.current)
        odds = PixelOdds.at(Clock.gauge(now, date, misses))
        Catalog::Rarity::TIERS.sort.reverse.map { |tier, rarity| Line.new(rarity:, weight: odds.fetch(tier, 0)) }
      end
    end
  end
end
