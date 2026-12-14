module Game
  module BrotherhoodWeek
    CACHE_LIFETIME = 1.minute

    def self.call(now: Time.current)
      Rails.cache.fetch("game/brotherhood_week", expires_in: CACHE_LIFETIME) { read(now.utc) }
    end

    def self.read(now)
      since = WeeklyGoal.week_start(now).in_time_zone("UTC")
      this_week = since..now
      last_week = (since - 1.week)..(now - 1.week)
      today = now.beginning_of_day..now
      {
        week: now.to_date.cweek,
        figures: {
          active_members: { count: active_members(now), last_week: active_members(now - 1.week), sub: members },
          discoveries: counts(FirstDiscovery, :discovered_at, this_week, last_week, today),
          packs: counts(Pack, :opened_at, this_week, last_week, today),
          trades: { count: accepted_trades(this_week).count, last_week: accepted_trades(last_week).count,
                    sub: accepted_trades(this_week).pluck(:proposer_id, :recipient_id).flatten.uniq.size },
          duels: { count: duels(this_week), last_week: duels(last_week), sub: nil }
        }
      }
    end

    def self.counts(model, column, this_week, last_week, today)
      { count: model.where(column => this_week).count, last_week: model.where(column => last_week).count, sub: model.where(column => today).count }
    end

    def self.active_members(now) = DailyBonusClaim.of_active_members(now).distinct.count(:player_id)
    def self.members = Accounts::PlayerDirectory.call.in_good_standing.where(bot_of_id: nil).count
    def self.accepted_trades(span) = Trade.where(status: "accepted", closed_at: span)

    def self.duels(span)
      Duel.where(state: "finished", ended_at: span, rules_version: DuelRules.shooting::VERSION..).where.not(mode: "practice").count
    end

    private_class_method :read, :counts, :active_members, :members, :accepted_trades, :duels
  end
end
