module Game
  class PassTurn < Operation
    include DuelShooting

    def call(player:, token:, move_number:)
      player = step require_player(player)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        step shooting_duel(duel, seats, move_number)
        role = seat_role(seats, player)
        step(role && duel.engine_state.shooter == role ? Success() : Failure(:not_your_move))
        play(duel, seats, engine::Shot.pass(role))
      end
    end
  end
end
