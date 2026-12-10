module Game
  module DuelsDue
    BOT_GRACE = 5.seconds
    OPEN = "state IN ('challenged', 'accepted', 'active')".freeze

    def self.call(now)
      versions = [ DuelRules.shooting::VERSION, DuelRules.of_kind(:lanes)::VERSION ]
      candidates = Duel.where(rules_version: versions).where.not(mode: "practice").where(OPEN)
        .where(move_deadline_at: ..now).includes(:seats, :placements)
      candidates.select { it.clock.due?(now) }.map(&:token) + bots_due(now) + lanes_bots_due(now)
    end

    def self.bots_due(now)
      Duel.practice.where(state: "active", shooter: DuelShooting::BOT_ROLE.to_s).where(move_deadline_at: ..(now - BOT_GRACE)).pluck(:token)
    end

    def self.lanes_bots_due(now)
      Duel.practice.where(state: "active", rules_version: DuelRules.of_kind(:lanes)::VERSION).where(move_deadline_at: ..(now - BOT_GRACE))
        .includes(:placements).reject { it.placed?(DuelShooting::BOT_ROLE) }.map(&:token)
    end

    private_class_method :bots_due, :lanes_bots_due
  end
end
