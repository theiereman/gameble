module Game
  class LapseChallenge < Operation
    include DuelSteps
    include DuelPot

    def call(player:, token:, move_number:)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        step due(DuelClock::LAPSABLE, duel, seats, move_number)
        step(DuelClock.new(duel, seats.values).action(Time.current) == :lapse ? Success() : Failure(:not_due))
        step(duel.lanes? && duel.state == "active" ? lapse_unplayed(player, duel, seats) : lapse(player, duel, seats))
        duel
      end
    end

    private

    def lapse_unplayed(player, duel, seats)
      settle_stakes(duel, seats, :draw).bind do
        duel.update!(state: "lapsed", ended_at: Time.current, move_number: next_move(duel))
        close_seats(DuelChallengeLapsed, player, duel, seats)
      end
    end
  end
end
