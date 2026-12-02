module Game
  module DuelDeadlines
    def self.settle(token, move_number = nil)
      duel = DuelByToken.call(token)
      return if duel.nil? || !duel.shooting? || (move_number && duel.move_number != move_number)
      return replay_bot(duel) if duel.practice?

      act(duel, duel.clock)
    end

    def self.act(duel, clock)
      case clock.action(Time.current)
      when :lapse
        mover = Accounts::PlayerById.call(clock.mover_seat&.player_id)
        LapseChallenge.new.call(player: mover, token: duel.token, move_number: duel.move_number) if mover
      when :pass then PassOverdueTurn.new.call(token: duel.token, move_number: duel.move_number)
      when :forfeit then ForfeitByAbsence.new.call(token: duel.token, move_number: duel.move_number)
      else requeue(duel, clock)
      end
    end

    def self.replay_bot(duel)
      DuelBotJob.perform_later(duel.token, duel.move_number) if duel.state == "active" && duel.shooter == DuelShooting::BOT_ROLE.to_s
    end

    def self.requeue(duel, clock)
      at = clock.deadline
      return unless duel.state == "active" && !duel.practice? && at && at > Time.current

      DuelDeadlineJob.set(wait_until: at + DuelClock::JOB_DELAY).perform_later(duel.token, duel.move_number)
    end

    private_class_method :replay_bot, :act, :requeue
  end
end
