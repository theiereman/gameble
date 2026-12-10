module Game
  class EndTradeChallenge < Operation
    include DuelSteps

    def call(player:, trade:)
      duel = Duel.find_by(trade_id: trade.id, state: DuelClock::CHALLENGE_STATES)
      return Success() unless duel

      transaction do
        duel, seats = lock_duel(duel)
        step end_challenge("cancelled", DuelChallengeCancelled, player, duel, seats)
        Success()
      end
    end

    class Silent < EndTradeChallenge
      include Game::Silent
    end
  end
end
