module Game
  module Squads
    # The squad's record: the settled wars its side won.
    module WarWins
      def self.of(squad) = counts([ squad.id ]).fetch(squad.id, 0)

      def self.counts(squad_ids)
        SquadWarSide.where(squad_id: squad_ids, id: SquadWar.where.not(winner_side_id: nil).select(:winner_side_id)).group(:squad_id).count
      end
    end
  end
end
