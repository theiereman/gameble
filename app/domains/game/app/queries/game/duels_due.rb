module Game
  module DuelsDue
    BOT_GRACE = 5.seconds
    OPEN = "state IN ('challenged', 'accepted', 'active')".freeze

    def self.call(now)
      candidates = Duel.where(rules_version: DuelRules.of_kind(:lanes)::VERSION).where.not(mode: "practice").where(OPEN)
        .where(move_deadline_at: ..now).includes(:seats, :placements)
      candidates.select { it.clock.due?(now) }.map(&:token) + bots_due(now)
    end

    def self.bots_due(now)
      Duel.practice.where(state: "active", rules_version: DuelRules.of_kind(:lanes)::VERSION).where(move_deadline_at: ..(now - BOT_GRACE))
        .includes(:placements).reject { it.placed?(DuelClock::BOT_ROLE) }.map(&:token)
    end

    private_class_method :bots_due
  end
end
