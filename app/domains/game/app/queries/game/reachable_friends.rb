module Game
  module ReachableFriends
    def self.call(player, now: Time.current)
      friends = FriendsOf.call(player).select { Visibility.open_to_friends?(it) && it.reachable_until.present? && it.reachable_until > now }
      busy = DuelSeat.where(player_id: friends.map(&:id), mode: "live", status: %w[seated invited]).pluck(:player_id)
      friends.reject { busy.include?(it.id) }
    end
  end
end
