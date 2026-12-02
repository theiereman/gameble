module Game
  module DuelInProgress
    def self.call(player)
      return if player.nil?

      seat = DuelSeat.includes(:duel).where(mode: "live").find_by(player_id: player.id, status: "seated")
      seat if seat&.duel&.state == "active"
    end

    def self.count(player) = call(player) ? 1 : 0
  end
end
