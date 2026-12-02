module Game
  class RefuseChallenge < Operation
    include DuelChallenging

    def call(player:, token:, move_number:)
      player = step require_player(player)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        step answerable(duel, seats, player, move_number)
        seats[:opponent].update!(status: "left")
        step duel_published(DuelChallengeRefused, player, duel, seats)
        duel
      end
    end
  end
end
