module Game
  class SeeDuelTurns < ApplicationOperation
    def call(player:, token:, turn:)
      seat = step lanes_seat(player, token)

      seat.with_lock { seat.update!(seen_turn: [ seat.seen_turn, [ turn, seat.duel.revealed_turns ].min ].max) }
      seat.seen_turn
    end

    private

    def lanes_seat(player, token)
      seat = DuelSeat.joins(:duel).find_by(player_id: player.id, game_duels: { token: })
      return Failure(:duel_not_found) unless seat

      seat.duel.lanes? ? Success(seat) : Failure(:superseded)
    end
  end
end
