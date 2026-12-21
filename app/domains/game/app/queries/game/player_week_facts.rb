module Game
  module PlayerWeekFacts
    VERY_RARE_FROM_TIER = 4

    LONG_STREAK = 7

    BROKEN_STREAK_REMEMBERED_DAYS = 7

    HISTORY_WEEKS = 52

    VeryRareCard = Data.define(:title, :tier)

    Facts = Data.define(:capsules_this_week, :capsules_last_week, :index, :rank, :ranked_count, :unlucky_weeks_in_a_row,
      :daily_bonus_streak, :broken_streak, :broken_streak_ended_days_ago, :days_since_last_seen, :account_age_days, :very_rare_card,
      :days_into_week)

    def self.call(player, locale:, now: Time.current)
      return unless player && listed?(player)

      now = now.utc
      standing = FortuneStanding.call(player, period: :week, now:)
      streak, broken_streak, broken_streak_ended_days_ago = streak_of(player, now)
      Facts.new(capsules_this_week: capsules(player, now), capsules_last_week: capsules(player, now - 1.week),
        index: (standing.index if standing.opened?), rank: standing.rank, ranked_count: (standing.ranked_count if standing.opened?),
        unlucky_weeks_in_a_row: unlucky_weeks(player, now), daily_bonus_streak: streak, broken_streak:, broken_streak_ended_days_ago:,
        days_since_last_seen: days_without_activity(player, now),
        account_age_days: days_since(player.created_at, now), very_rare_card: very_rare_card(player, now, locale),
        days_into_week: (now.to_date - WeeklyGoal.week_start(now).to_date).to_i)
    end

    def self.listed?(player)
      Accounts::PlayerDirectory.call.in_good_standing.where.not(visibility: :private).where(bot_of_id: nil).exists?(id: player.id)
    end

    def self.capsules(player, time)
      Fortune.week_of(time).find_by(player_id: player.id)&.packs_by_kind&.values&.sum || 0
    end

    def self.unlucky_weeks(player, now)
      this_week = WeeklyGoal.week_start(now)
      indexes = Fortune.where(player_id: player.id, week_start: (this_week - HISTORY_WEEKS.weeks)..this_week)
        .pluck(:week_start, :z_score).to_h { |week_start, z_score| [ week_start, FortuneScale.of(z_score) ] }
      week = indexes.key?(this_week) ? this_week : this_week - 1.week
      count = 0
      count += 1 while indexes[week - (count * 7).days]&.negative?
      count
    end

    def self.streak_of(player, now)
      today = DailyBonusClaim.day_of(now)
      runs = runs_of(DailyBonusClaim.where(player_id: player.id, day: ..today).order(day: :desc).pluck(:day))
      latest = runs.first
      return [ 0, nil, nil ] unless latest

      return [ latest.size, nil, nil ] if latest.first >= today - 1

      broken = latest.size >= LONG_STREAK && latest.first >= today - 2 - BROKEN_STREAK_REMEMBERED_DAYS
      [ 0, (latest.size if broken), (today - latest.first if broken) ]
    end

    def self.runs_of(days_descending)
      days_descending.slice_when { |later, earlier| later - earlier > 1 }.to_a
    end

    def self.days_since(time, now)
      [ (now.to_date - time.utc.to_date).to_i, 0 ].max if time
    end

    def self.days_without_activity(player, now)
      today = now.to_date
      latest = [ Pack.where(player_id: player.id, opened_at: ...today.in_time_zone("UTC")).maximum(:opened_at)&.to_date,
        DailyBonusClaim.where(player_id: player.id, day: ...today).maximum(:day) ].compact.max
      (today - latest).to_i if latest
    end

    def self.very_rare_card(player, now, locale)
      packs = Pack.where(player_id: player.id, opened_at: WeeklyGoal.week_start(now).in_time_zone("UTC")..now)
        .order(opened_at: :desc, id: :desc).pluck(:card_season_ids)
      tiers = Catalog::CardSeasonTiers.call(packs.flatten)
      newest_first = packs.flat_map(&:reverse).select { tiers.fetch(it, 1) >= VERY_RARE_FROM_TIER }.uniq
      return if newest_first.empty?

      views = Catalog::CardViews.call(newest_first, locale:)
      found = newest_first.find { views.key?(it) }
      VeryRareCard.new(title: views.fetch(found).title, tier: tiers.fetch(found)) if found
    end

    private_class_method :listed?, :capsules, :unlucky_weeks, :streak_of, :runs_of, :days_since, :days_without_activity, :very_rare_card
  end
end
