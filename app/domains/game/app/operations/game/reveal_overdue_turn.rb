module Game
  class RevealOverdueTurn < ApplicationOperation
    include DuelTurnSteps

    def call(token:, turn:)
      duel = DuelByToken.call(token)
      step(duel ? Success() : Failure(:duel_not_found))

      transaction do
        duel, seats = lock_duel(duel)
        step open_turn(duel, turn)
        step overdue(duel, seats, :reveal)
        step reveal(duel, seats)
        duel
      end
    end
  end
end
