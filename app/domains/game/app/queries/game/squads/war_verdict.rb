module Game
  module Squads
    # Who won a war and what decided it: most fronts, then standard capsules, then sales revenue on the market, and as a last resort the older squad.
    module WarVerdict
      Verdict = Data.define(:winner, :loser, :decided_by, :fronts_won)

      def self.of(figures)
        first, second = figures
        fronts_won = { first => fronts_over(first, second), second => fronts_over(second, first) }
        decided_by, order = [ [ :fronts, fronts_won[first] <=> fronts_won[second] ], [ :capsules, first.capsules <=> second.capsules ], [ :sales, first.sales <=> second.sales ] ].find { it.last != 0 }
        winner = decided_by ? (order.positive? ? first : second) : older(first, second)
        Verdict.new(winner:, loser: winner.equal?(first) ? second : first, decided_by: decided_by || :age, fronts_won:)
      end

      def self.fronts_over(side, other) = WarFigures::FRONTS.count { side.public_send(it) > other.public_send(it) }

      def self.older(first, second)
        [ first, second ].min_by { [ it.side.squad.created_at, it.side.squad_id ] }
      end

      private_class_method :fronts_over, :older
    end
  end
end
