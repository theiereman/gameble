module Game
  module DuelChallenging
    include DuelShooting

    private

    def answerable(duel, seats, player, move_number)
      return Failure(:challenge_over) unless duel.state == "challenged"
      return Failure(:not_your_move) unless invited?(seats, player) && duel.move_number == move_number

      DuelClock.new(duel, seats.values).due?(Time.current) ? Failure(:challenge_over) : Success()
    end

    def invited?(seats, player) = seats[:opponent].player_id == player.id && seats[:opponent].status == "invited"

    def lapse_enqueued(duel)
      token = duel.token
      move_number = duel.move_number
      at = duel.move_deadline_at + DuelClock::JOB_DELAY
      ActiveRecord.after_all_transactions_commit { DuelDeadlineJob.set(wait_until: at).perform_later(token, move_number) }
    end
  end
end
