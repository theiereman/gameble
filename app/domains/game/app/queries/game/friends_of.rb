module Game
  module FriendsOf
    def self.call(player)
      return [] unless player

      Accounts::PlayerDirectory.call.in_good_standing.where(id: Connections.ids_for(player)).order(:persona_name, :id).to_a
    end
  end
end
