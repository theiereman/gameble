module Game
  module Squads
    # A squad's Palmarès: its settled wars, newest first, each with the opponent and each side's score: a percentage, or a number of fronts for a war settled without one.
    module WarRecord
      Row = Data.define(:opponent, :won, :ours, :theirs, :by_share, :decided_by, :starts_at) do
        def won? = won

        def by_share? = by_share

        def tiebreak = (decided_by unless %w[average fronts].include?(decided_by))
      end

      def self.for(squad)
        own_sides = SquadWarSide.where(squad_id: squad.id, war_id: SquadWar.settled.select(:id)).includes(:war).to_a
        return [] if own_sides.empty?

        rivals = SquadWarSide.where(war_id: own_sides.map(&:war_id)).where.not(squad_id: squad.id).includes(:squad).index_by(&:war_id)
        own_sides.sort_by { [ -it.war.starts_at.to_i, -it.id ] }.map do |side|
          rival = rivals.fetch(side.war_id)
          Row.new(opponent: rival.squad, won: side.won?, ours: side.score, theirs: rival.score, by_share: side.scored_by_share?, decided_by: side.war.decided_by, starts_at: side.war.starts_at)
        end
      end
    end
  end
end
