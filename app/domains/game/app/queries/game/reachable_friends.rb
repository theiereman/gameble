module Game
  module ReachableFriends
    def self.call(player, now: Time.current)
      open = FriendsOf.call(player).select { ProfileAccess.open_to_friends?(it) }
      reachable = Accounts::ReachablePlayerIds.among(open.map(&:id), now:)
      friends = open.select { reachable.include?(it.id) }
      busy = DuelSeat.where(player_id: friends.map(&:id), mode: "live", status: %w[seated invited]).pluck(:player_id)
      friends.reject { busy.include?(it.id) }
    end
  end
end
