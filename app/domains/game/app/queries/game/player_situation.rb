module Game
  module PlayerSituation
    NEW_PLAYER_MAX_AGE_DAYS = 7
    RETURN_AFTER_ABSENCE_DAYS = 7
    BROKEN_STREAK_MIN_DAYS = 7
    BROKEN_STREAK_ENDED_DAYS_AGO_RANGE = (2..4)
    LONG_STREAK_DAYS = 14
    VERY_LUCKY_INDEX = 300
    VERY_UNLUCKY_INDEX = -300
    INACTIVE_MAX_CAPSULES = 3
    UNLUCKY_WEEKS_IN_A_ROW = 3
    ASSIDUOUS_MIN_CAPSULES = 20
    ASSIDUOUS_UNLUCKY_INDEX = -100
    ASSIDUOUS_MIN_STREAK_DAYS = 7
    RANKING_MIN_PLAYERS = 3
    TOP_SHARE_PERCENT = 10
    MIDDLE_INDEX_RANGE = (-49..49)
    WEEK_WITHOUT_CAPSULE_LAST_WEEK_RANGE = (5..40)
    HEAVY_OPENER_MIN_CAPSULES = 25
    WEEK_WITHOUT_CAPSULE_MIN_DAYS_INTO_WEEK = 3

    PRECEDENCE = %i[
      new_player return_after_absence broken_streak very_rare_card three_unlucky_weeks_in_a_row assiduous_but_unlucky
      very_unlucky_and_inactive last_of_the_ranking top_of_the_ranking very_lucky long_streak heavy_opener
      week_without_capsule middle_of_the_ranking
    ].freeze

    def self.call(facts)
      return unless facts

      PRECEDENCE.find { send(:"#{it}?", facts) }
    end

    def self.new_player?(facts) = facts.account_age_days <= NEW_PLAYER_MAX_AGE_DAYS

    def self.return_after_absence?(facts) = (facts.days_since_last_seen || 0) >= RETURN_AFTER_ABSENCE_DAYS

    def self.broken_streak?(facts)
      (facts.broken_streak || 0) >= BROKEN_STREAK_MIN_DAYS && BROKEN_STREAK_ENDED_DAYS_AGO_RANGE.cover?(facts.broken_streak_ended_days_ago)
    end

    def self.very_rare_card?(facts) = !facts.very_rare_card.nil?

    def self.three_unlucky_weeks_in_a_row?(facts) = facts.unlucky_weeks_in_a_row >= UNLUCKY_WEEKS_IN_A_ROW

    def self.assiduous_but_unlucky?(facts)
      facts.capsules_this_week >= ASSIDUOUS_MIN_CAPSULES && (facts.index || 0) <= ASSIDUOUS_UNLUCKY_INDEX &&
        facts.daily_bonus_streak >= ASSIDUOUS_MIN_STREAK_DAYS
    end

    def self.very_unlucky_and_inactive?(facts)
      !facts.index.nil? && facts.index <= VERY_UNLUCKY_INDEX && facts.capsules_this_week <= INACTIVE_MAX_CAPSULES
    end

    def self.last_of_the_ranking?(facts)
      ranked?(facts) && facts.rank == facts.ranked_count && facts.index.negative? &&
        facts.ranked_count >= RANKING_MIN_PLAYERS
    end

    def self.top_of_the_ranking?(facts)
      ranked?(facts) && facts.ranked_count >= RANKING_MIN_PLAYERS && facts.index.positive? &&
        facts.rank <= [ facts.ranked_count / TOP_SHARE_PERCENT, 1 ].max
    end

    def self.very_lucky?(facts) = !facts.index.nil? && facts.index >= VERY_LUCKY_INDEX

    def self.long_streak?(facts) = facts.daily_bonus_streak >= LONG_STREAK_DAYS

    def self.heavy_opener?(facts) = facts.capsules_this_week >= HEAVY_OPENER_MIN_CAPSULES

    def self.week_without_capsule?(facts)
      facts.days_into_week >= WEEK_WITHOUT_CAPSULE_MIN_DAYS_INTO_WEEK && facts.capsules_this_week.zero? &&
        WEEK_WITHOUT_CAPSULE_LAST_WEEK_RANGE.cover?(facts.capsules_last_week)
    end

    def self.middle_of_the_ranking?(facts)
      ranked?(facts) && MIDDLE_INDEX_RANGE.cover?(facts.index) && facts.rank * 3 > facts.ranked_count &&
        facts.rank * 3 <= facts.ranked_count * 2
    end

    def self.ranked?(facts) = !facts.rank.nil? && !facts.index.nil? && !facts.ranked_count.nil?

    private_class_method(*(PRECEDENCE.map { :"#{it}?" } + [ :ranked? ]))
  end
end
