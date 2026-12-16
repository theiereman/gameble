module Game
  module DailyPixel
    module Reward
      Line = Data.define(:rarity, :weight)

      def self.gauge(date:, misses:, now: Time.current) = Clock.gauge(now, date, misses)

      def self.call(date:, misses:, now: Time.current)
        odds = PixelOdds.at(Clock.gauge(now, date, misses))
        Catalog::Rarity::TIERS.sort.reverse.map { |tier, rarity| Line.new(rarity:, weight: odds.fetch(tier, 0)) }
      end
    end
  end
end
