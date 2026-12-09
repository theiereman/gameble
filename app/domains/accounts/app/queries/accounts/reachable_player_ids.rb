module Accounts
  module ReachablePlayerIds
    def self.among(player_ids, now: Time.current)
      Presence.live(now).joins(:player).merge(Player.in_good_standing).where(player_id: player_ids).distinct.pluck(:player_id)
    end

    def self.reachable?(player, now: Time.current)
      among([ player.id ], now:).any?
    end
  end
end
