module Game
  module Squads
    module MembersOf
      Row = Data.define(:player, :leader, :joined_at) do
        def leader? = leader
      end

      def self.call(squad)
        joined_at = SquadMember.where(squad_id: squad.id).pluck(:player_id, :joined_at).to_h
        players = Accounts::PlayerDirectory.call.in_good_standing.where(id: joined_at.keys).index_by(&:id)
        rows = joined_at.filter_map { |id, at| players[id] && Row.new(player: players[id], leader: id == squad.leader_id, joined_at: at) }
        rows.sort_by { [ it.leader ? 0 : 1, it.joined_at, it.player.id ] }
      end

      def self.find(squad, token) = (call(squad).find { it.player.token == token } if token.is_a?(String))

      def self.count(squad) = SquadMember.where(squad_id: squad.id).count
    end
  end
end
