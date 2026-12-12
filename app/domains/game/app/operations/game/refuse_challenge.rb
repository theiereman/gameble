module Game
  class RefuseChallenge < Operation
    include DuelChallenging

    def call(player:, token:, move_number:)
      player = step require_player(player)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        step answerable(duel, seats, player, move_number)
        step(duel.trade_id ? hand_trade_back(player, duel, seats) : refuse_quietly(player, duel, seats))
        duel
      end
    end

    private

    def refuse_quietly(player, duel, seats)
      seats[:opponent].update!(status: "left")
      duel_published(DuelChallengeRefused, player, duel, seats)
    end

    def hand_trade_back(player, duel, seats) = end_challenge("cancelled", DuelChallengeCancelled, player, duel, seats)
  end
end
