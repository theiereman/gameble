module Game
  module SquadMembership
    SEATS = Squads::MAX_MEMBERS

    def self.squad_of(player)
      return if player.nil?

      Squad.live.joins(:members).find_by(game_squad_members: { player_id: player.id })
    end

    def self.member?(player, squad) = squad.present? && player.present? && SquadMember.exists?(squad_id: squad.id, player_id: player.id)

    def self.leader?(player, squad) = member?(player, squad) && squad.leader_id == player.id
  end
end
