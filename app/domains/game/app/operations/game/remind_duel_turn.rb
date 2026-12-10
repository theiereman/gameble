module Game
  class RemindDuelTurn < ApplicationOperation
    include DuelTurnSteps

    def call(token:, turn:)
      duel = Duel.find_by(token:)
      step(duel ? Success() : Failure(:duel_not_found))

      transaction do
        duel, seats = lock_duel(duel)
        step open_turn(duel, turn)
        step(duel.deferred? ? Success() : Failure(:not_deferred))
        step closing_soon(duel)
        DuelNotice.remind(duel, seats)
        data = { duel_id: duel.id, challenger_id: seats[:challenger].player_id, opponent_id: seats[:opponent].player_id }
        publish(DuelTurnReminded.new(data:), stream_name: Operation.stream_name(seats[:challenger].player_id))
        duel
      end
    end

    private

    # A first placement may move the deadline after the reminder was queued.
    def closing_soon(duel)
      left = duel.move_deadline_at - Time.current
      left.positive? && left <= DuelClock::REMINDER ? Success() : Failure(:not_due)
    end
  end
end
