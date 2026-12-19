module Game
  module Squads
    # Squads a player may want to join: one squad, the squads their friends sit in, or the open ones with their friends' first.
    # A friend counts only while in good standing with a profile open to friends; a squad is joinable by a player in no squad,
    # when it is public, has a free seat and never removed them.
    module SquadsToJoin
      Row = Data.define(:squad, :members, :wins, :friends, :joinable) do
        def full? = members >= MAX_MEMBERS

        def private? = !squad.public?

        def joinable? = joinable
      end

      def self.of(squad, viewer) = rows(viewer, [ squad ]).first

      def self.every(viewer) = rows(viewer, Squad.live.to_a)

      def self.of_friends(player)
        friends = open_friends(Connections.ids_for(player, kinds: %i[friend]))
        return [] if friends.empty?

        squads = Squad.live.where(id: SquadMember.where(player_id: friends.map(&:id)).select(:squad_id))
          .where.not(id: SquadMember.where(player_id: player.id).select(:squad_id)).to_a
        rows(player, squads).sort_by { [ -it.friends.size, -it.wins, it.squad.name_key, it.squad.id ] }
      end

      def self.open_to(player, limit:)
        squads = Squad.live.where(visibility: "public").where(id: SquadMember.group(:squad_id).having("COUNT(*) < ?", MAX_MEMBERS).select(:squad_id))
          .where.not(id: SquadExclusion.where(player_id: player.id).select(:squad_id)).to_a
        return [] if squads.empty?

        rows(player, squads).sort_by { [ it.friends.empty? ? 1 : 0, -it.wins, it.squad.name_key, it.squad.id ] }.first(limit)
      end

      def self.rows(viewer, squads)
        ids = squads.map(&:id)
        members = SquadMember.where(squad_id: ids).group(:squad_id).count
        wins = WarWins.counts(ids)
        friends = friends_by_squad(viewer, ids)
        barred = barred_ids(viewer, ids)
        squads.map do |squad|
          count = members.fetch(squad.id, 0)
          Row.new(squad:, members: count, wins: wins.fetch(squad.id, 0), friends: friends.fetch(squad.id, []),
            joinable: squad.public? && count < MAX_MEMBERS && !barred.include?(squad.id))
        end
      end
      private_class_method :rows

      def self.friends_by_squad(viewer, squad_ids)
        friend_ids = Connections.ids_for(viewer, kinds: %i[friend])
        return {} if friend_ids.empty?

        seats = SquadMember.where(squad_id: squad_ids, player_id: friend_ids).pluck(:player_id, :squad_id).to_h
        seats.empty? ? {} : open_friends(seats.keys).group_by { seats.fetch(it.id) }
      end
      private_class_method :friends_by_squad

      def self.barred_ids(viewer, squad_ids)
        return squad_ids if viewer.nil? || viewer.removed? || SquadMember.exists?(player_id: viewer.id)

        SquadExclusion.where(player_id: viewer.id, squad_id: squad_ids).pluck(:squad_id)
      end
      private_class_method :barred_ids

      def self.open_friends(ids)
        return [] if ids.empty?

        Accounts::PlayerDirectory.call.in_good_standing.where(id: ids).order(:persona_name, :id).select { ProfileAccess.open_to_friends?(it) }
      end
      private_class_method :open_friends
    end
  end
end
