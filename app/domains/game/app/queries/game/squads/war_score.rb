module Game
  module Squads
    # A squad's war score is the mean of its part of each front, a front nobody scored on counting half for each side.
    module WarScore
      def self.part(ours, theirs) = ours + theirs == 0 ? Rational(1, 2) : Rational(ours, ours + theirs)

      def self.of(pairs) = pairs.sum(Rational(0)) { |ours, theirs| part(ours, theirs) } / pairs.size

      def self.percent(score)
        rounded = (score * 100).round
        return rounded unless rounded == 50

        50 + (score <=> Rational(1, 2))
      end
    end
  end
end
