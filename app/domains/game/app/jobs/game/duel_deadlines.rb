module Game
  module DuelDeadlines
    def self.settle(token, move_number = nil)
      duel = DuelByToken.call(token)
      return if duel.nil? || duel.rules_version == DuelRules::VERSION || (move_number && duel.move_number != move_number)
      return replay_bot(duel) if duel.practice?

      clock = duel.clock
      return unless clock.open? && (mover = Accounts::PlayerById.call(clock.mover_seat&.player_id))

      LapseChallenge.new.call(player: mover, token:, move_number: duel.move_number) if duel.state == "challenged"
    end

    def self.replay_bot(duel)
      DuelBotJob.perform_later(duel.token, duel.move_number) if duel.state == "active" && duel.shooter == DuelShooting::BOT_ROLE.to_s
    end

    private_class_method :replay_bot
  end
end
