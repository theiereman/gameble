module Game
  module DuelDeadlines
    def self.settle(token, stamp = nil)
      duel = DuelByToken.call(token)
      return if duel.nil? || !clocked?(duel) || (stamp && duel.job_stamp != stamp)
      return replay_bot(duel) if duel.practice?

      act(duel, duel.clock)
    end

    def self.clocked?(duel) = duel.shooting? || (duel.lanes? && duel.current_rules?)

    def self.act(duel, clock)
      case clock.action(Time.current)
      when :lapse
        mover = Accounts::PlayerById.call(clock.mover_seat&.player_id)
        LapseChallenge.new.call(player: mover, token: duel.token, move_number: duel.move_number) if mover
      when :pass then PassOverdueTurn.new.call(token: duel.token, move_number: duel.move_number)
      when :reveal then RevealOverdueTurn.new.call(token: duel.token, turn: duel.awaited_turn)
      when :forfeit then forfeit(duel)
      else requeue(duel, clock)
      end
    end

    def self.forfeit(duel)
      awaited = duel.lanes? ? { turn: duel.awaited_turn } : { move_number: duel.move_number }
      ForfeitByAbsence.new.call(token: duel.token, **awaited)
    end

    def self.replay_bot(duel)
      DuelBotJob.perform_later(duel.token, duel.job_stamp) if bot_owes_a_move?(duel)
    end

    def self.bot_owes_a_move?(duel)
      return false unless duel.state == "active"
      return duel.shooter == DuelShooting::BOT_ROLE.to_s if duel.shooting?

      duel.move_deadline_at <= Time.current && !duel.placed?(DuelShooting::BOT_ROLE)
    end

    def self.requeue(duel, clock)
      at = clock.deadline
      return unless duel.state == "active" && !duel.practice? && at
      return unless (duel.lanes? ? at + DuelClock::JOB_DELAY : at) > Time.current

      DuelDeadlineJob.set(wait_until: at + DuelClock::JOB_DELAY).perform_later(duel.token, duel.job_stamp)
    end

    private_class_method :clocked?, :replay_bot, :bot_owes_a_move?, :act, :forfeit, :requeue
  end
end
