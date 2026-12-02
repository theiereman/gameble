module Game
  class ForfeitByAbsence < ApplicationOperation
    include DuelShooting

    def call(token:, move_number:)
      duel = step open_duel(token)

      transaction do
        duel, seats = lock_duel(duel)
        step shooting_duel(duel, seats, move_number)
        step overdue(duel, seats, :forfeit)
        state = duel.engine_state
        conclude(duel, seats, engine.lose(state, state.shooter, :absence))
        duel
      end
    end
  end
end
