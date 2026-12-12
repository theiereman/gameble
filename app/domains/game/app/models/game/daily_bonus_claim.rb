module Game
  class DailyBonusClaim < ApplicationRecord
    self.table_name = "game_daily_bonus_claims"

    ACTIVE_DAYS = 30

    scope :of_active_members, ->(now) {
      today = day_of(now)
      where(day: (today - (ACTIVE_DAYS - 1))..today, player_id: Accounts::PlayerDirectory.call.in_good_standing.where(bot_of_id: nil).select(:id))
    }

    def self.day_of(now) = now.utc.to_date
  end
end
