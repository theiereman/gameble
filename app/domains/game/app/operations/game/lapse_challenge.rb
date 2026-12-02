module Game
  class LapseChallenge < Operation
    include DuelSteps

    def call(player:, token:, move_number:)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        step due(DuelClock::LAPSABLE, duel, seats, move_number)
        step(DuelClock.new(duel, seats.values).action(Time.current) == :lapse ? Success() : Failure(:not_due))
        step lapse(player, duel, seats)
        duel
      end
    end
  end
end
