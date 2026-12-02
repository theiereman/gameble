module Game
  module DuelDeadlines
    def self.settle(token, move_number = nil)
      duel = DuelByToken.call(token)
      return if duel.nil? || duel.rules_version == DuelRules::VERSION || (move_number && duel.move_number != move_number)

      clock = duel.clock
      return unless clock.open? && (mover = Accounts::PlayerById.call(clock.mover_seat&.player_id))

      LapseChallenge.new.call(player: mover, token:, move_number: duel.move_number) if duel.state == "challenged"
    end
  end
end
