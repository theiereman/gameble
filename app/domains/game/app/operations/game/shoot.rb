module Game
  class Shoot < Operation
    include DuelShooting

    def call(player:, token:, move_number:, card:, target: nil, shot_token: nil)
      player = step require_player(player)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        recorded = duel.shots.find_by(token: shot_token) if shot_token.present?
        next recorded if recorded

        step shooting_duel(duel, seats, move_number)
        role = step seated_role(seats, player, duel)
        play(duel, seats, drawn_shot(duel.engine_state, role, card, target), token: shot_token.presence)
      end
    end

    private

    def seated_role(seats, player, duel)
      role = seat_role(seats, player)
      role && duel.engine_state.shooter == role ? Success(role) : Failure(:not_your_move)
    end
  end
end
