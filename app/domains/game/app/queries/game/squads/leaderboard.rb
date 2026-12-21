module Game
  module Squads
    # Every live squad ranked by the wars it won, then by the fewest wars it took; a seat is offered as on the directory.
    module Leaderboard
      PODIUM = 3

      Row = Data.define(:rank, :squad, :members, :wars, :wins, :joinable, :own) do
        def full? = members >= MAX_MEMBERS

        def private? = !squad.public?

        def joinable? = joinable

        def own? = own
      end

      def self.call(viewer)
        rows = SquadsToJoin.every(viewer)
        wars = WarWins.fought_counts(rows.map { it.squad.id })
        own_id = viewer && SquadMember.where(player_id: viewer.id).pick(:squad_id)
        ranked = rows.sort_by { [ -it.wins, wars.fetch(it.squad.id, 0), it.squad.name_key, it.squad.id ] }
        ranked.each.with_index(1).map do |row, rank|
          Row.new(rank:, squad: row.squad, members: row.members, wars: wars.fetch(row.squad.id, 0), wins: row.wins, joinable: row.joinable?,
            own: row.squad.id == own_id)
        end
      end
    end
  end
end
