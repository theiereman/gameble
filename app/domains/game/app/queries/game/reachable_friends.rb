module Game
  module ReachableFriends
    def self.call(player, now: Time.current)
      open = (FriendsOf.call(player) | opponents(player, now)).select { ProfileAccess.open_to_friends?(it) }
      reachable = Accounts::ReachablePlayerIds.among(open.map(&:id), now:)
      friends = open.select { reachable.include?(it.id) }
      busy = DuelSeat.where(player_id: friends.map(&:id), mode: "live", status: %w[seated invited]).pluck(:player_id)
      friends.reject { busy.include?(it.id) }
    end

    def self.opponents(player, now) = Accounts::PlayerDirectory.call.in_good_standing.where(id: Squads::WarBetween.opponent_ids(player, at: now)).to_a
    private_class_method :opponents
  end
end
