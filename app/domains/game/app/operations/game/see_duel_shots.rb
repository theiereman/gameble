module Game
  class SeeDuelShots < ApplicationOperation
    def call(player:, token:)
      seat = DuelSeat.joins(:duel).find_by(player_id: player.id, mode: "deferred", game_duels: { token: })
      return Failure(:duel_not_found) unless seat

      seat.update!(seen_move_number: seat.duel.move_number)
      Success()
    end
  end
end
