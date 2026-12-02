module Game
  class ReleaseDuelSeats < Operation
    def call(player:)
      player = step require_account(player)

      transaction do
        DuelSeat.where(player_id: player.id, status: "left").update_all(player_id: nil, updated_at: Time.current)
        player
      end
    end
  end
end
