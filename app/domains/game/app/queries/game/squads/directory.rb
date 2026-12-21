module Game
  module Squads
    module Directory
      Row = Data.define(:squad, :members, :wins) do
        def full? = members >= MAX_MEMBERS
      end

      def self.call
        counts = SquadMember.group(:squad_id).count
        squads = Squad.live.where(visibility: "public").to_a
        wins = WarWins.counts(squads.map(&:id))
        rows = squads.map { Row.new(squad: it, members: counts.fetch(it.id, 0), wins: wins.fetch(it.id, 0)) }
        rows.sort_by { [ it.full? ? 1 : 0, -it.wins, it.squad.name_key, it.squad.id ] }
      end
    end
  end
end
