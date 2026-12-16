module Game
  module DailyPixel
    module Reward
      Line = Data.define(:rarity, :weight)

      def self.gauge_percent(date:, misses:, now: Time.current) = Clock.gauge(now, date, misses) / (Clock::FULL_GAUGE / 100)

      def self.call(date:, misses:, now: Time.current)
        odds = PixelOdds.at(Clock.gauge(now, date, misses))
        Catalog::Rarity::TIERS.sort.reverse.map { |tier, rarity| Line.new(rarity:, weight: odds.fetch(tier, 0)) }
      end
    end
  end
end
