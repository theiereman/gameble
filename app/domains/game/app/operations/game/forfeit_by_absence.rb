module Game
  class ForfeitByAbsence < ApplicationOperation
    include DuelShooting

    def call(token:, move_number: nil, turn: nil)
      duel = DuelByToken.call(token)
      step(duel ? Success() : Failure(:duel_not_found))
      return forfeit_turn(duel, turn) if turn || duel.lanes?

      forfeit_shot(token, move_number)
    end

    private

    def forfeit_shot(token, move_number)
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

    def forfeit_turn(duel, turn)
      transaction do
        duel, seats = lock_duel(duel)
        step open_turn(duel, turn)
        step overdue(duel, seats, :forfeit)
        roles = DuelClock.new(duel, seats.values).forfeiting_roles(Time.current)
        winner = DuelRules.for(duel.rules_version).lose(duel.revealed_board, roles, :absence).result
        step settle_seum(duel, seats, winner)
        step finish(duel, seats, ending: :absence, winner:, attributes: { move_number: next_move(duel), move_deadline_at: nil })
        duel
      end
    end
  end
end
