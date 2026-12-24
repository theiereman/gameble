module Game
  module PendingChallenge
    ANSWER_SECONDS = DuelClock::ACCEPT.to_i

    def self.sent(player) = find(player, "seated", "challenger", DuelClock::CHALLENGE_STATES)

    def self.received(player) = find(player, "invited", "opponent", "challenged")

    def self.find(player, status, role, states)
      return if player.nil?

      seats = DuelSeat.where(player_id: player.id, mode: "live", status:, role:).select(:duel_id)
      Duel.includes(:seats).where(id: seats, state: states, rules_version: DuelRules.of_kind(:lanes)::VERSION)
        .where("move_deadline_at > ?", Time.current).first
    end
    private_class_method :find
  end
end
