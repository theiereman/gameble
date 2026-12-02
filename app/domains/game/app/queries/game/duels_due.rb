module Game
  module DuelsDue
    BOT_GRACE = 5.seconds
    OPEN = "state IN ('challenged', 'active')".freeze
    DEADLINE_PASSED = <<~SQL.squish.freeze
      move_deadline_at <= :now OR EXISTS (
        SELECT 1 FROM game_duel_seats WHERE duel_id = game_duels.id AND present_until <= :lapsed_lease)
    SQL

    def self.call(now)
      candidates = Duel.where.not(rules_version: DuelRules::VERSION).where.not(mode: "practice").where(OPEN)
        .where(DEADLINE_PASSED, now:, lapsed_lease: now - DuelClock::ABSENCE).includes(:seats, :rounds)
      candidates.select { it.clock.due?(now) }.map(&:token) + bots_due(now)
    end

    def self.bots_due(now)
      Duel.practice.where(state: "active", shooter: DuelShooting::BOT_ROLE.to_s).where(move_deadline_at: ..(now - BOT_GRACE)).pluck(:token)
    end

    private_class_method :bots_due
  end
end
