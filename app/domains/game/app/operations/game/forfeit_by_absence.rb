module Game
  class ForfeitByAbsence < ApplicationOperation
    include DuelTurnSteps

    def call(token:, turn:)
      duel = DuelByToken.call(token)
      step(duel ? Success() : Failure(:duel_not_found))

      transaction do
        duel, seats = lock_duel(duel)
        step open_turn(duel, turn)
        step overdue(duel, seats, :forfeit)
        roles = DuelClock.new(duel, seats.values).forfeiting_roles(Time.current)
        winner = DuelRules.for(duel.rules_version).lose(duel.revealed_board, roles, :absence).result
        step finish(duel, seats, ending: :absence, winner:, attributes: { move_number: next_move(duel), move_deadline_at: nil })
        duel
      end
    end
  end
end
