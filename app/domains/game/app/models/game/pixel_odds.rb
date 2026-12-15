module Game
  module PixelOdds
    # The Pixel capsule's odds at a gauge (basis points, 10 000 at the top, 0 at the floor): the top table
    # slid toward the standard capsule's, rounded to whole weights that sum to the draw's total.
    def self.at(gauge)
      share = gauge.clamp(0, DrawOdds::TOTAL)
      tiers = DrawOdds::REGULAR.keys | DrawOdds::PIXEL_TOP.keys
      exact = tiers.index_with do |tier|
        DrawOdds::PIXEL_TOP.fetch(tier, 0) * share + DrawOdds::REGULAR.fetch(tier, 0) * (DrawOdds::TOTAL - share)
      end
      round_to_total(exact).reject { |_, weight| weight.zero? }
    end

    # Largest remainder: whole parts first, the missing units to the biggest fractions, the lower tier on a tie.
    def self.round_to_total(exact)
      weights = exact.transform_values { it / DrawOdds::TOTAL }
      missing = DrawOdds::TOTAL - weights.values.sum
      exact.keys.sort_by { |tier| [ -(exact.fetch(tier) % DrawOdds::TOTAL), tier ] }.first(missing).each { weights[it] += 1 }
      weights.sort.to_h
    end
    private_class_method :round_to_total
  end
end
