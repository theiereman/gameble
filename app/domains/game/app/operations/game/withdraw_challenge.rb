module Game
  class WithdrawChallenge < Operation
    include DuelSteps

    def call(player:, token:, move_number:)
      player = step require_player(player)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        step(seats[:challenger].player_id == player.id && duel.move_number == move_number ? Success() : Failure(:not_your_move))
        step end_challenge("cancelled", DuelChallengeCancelled, player, duel, seats, open: %w[accepted])
        duel
      end
    end
  end
end
