module Game
  class PassOverdueTurn < ApplicationOperation
    include DuelShooting

    def call(token:, move_number:)
      duel = step open_duel(token)

      transaction do
        duel, seats = lock_duel(duel)
        step shooting_duel(duel, seats, move_number)
        step overdue(duel, seats, :pass)
        play(duel, seats, engine::Shot.pass(duel.engine_state.shooter))
      end
    end
  end
end
