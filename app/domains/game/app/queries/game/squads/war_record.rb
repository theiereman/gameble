module Game
  module Squads
    # A squad's Palmarès: its settled wars, newest first, each with the opponent and the fronts each side won.
    module WarRecord
      Row = Data.define(:opponent, :won, :ours, :theirs, :decided_by, :starts_at) do
        def won? = won

        def tiebreak = (decided_by unless decided_by == "fronts")
      end

      def self.for(squad)
        own_sides = SquadWarSide.where(squad_id: squad.id, war_id: SquadWar.where(status: "settled").select(:id)).includes(:war).to_a
        return [] if own_sides.empty?

        rivals = SquadWarSide.where(war_id: own_sides.map(&:war_id)).where.not(squad_id: squad.id).includes(:squad).index_by(&:war_id)
        own_sides.sort_by { [ -it.war.starts_at.to_i, -it.id ] }.map do |side|
          rival = rivals.fetch(side.war_id)
          Row.new(opponent: rival.squad, won: side.war.winner_side_id == side.id, ours: side.fronts_won, theirs: rival.fronts_won, decided_by: side.war.decided_by, starts_at: side.war.starts_at)
        end
      end
    end
  end
end
