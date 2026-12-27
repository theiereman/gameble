module Game
  class Referral < ApplicationRecord
    self.table_name = "game_referrals"

    WEEKLY_CAPSULES = 3
    NEWCOMER_WINDOW = 1.day

    scope :unsettled, -> { where(settled_at: nil) }
    scope :waiting, -> { where(pack_id: nil).where.not(earned_at: nil) }
    scope :earned_in_week_of, ->(referrer_id, now) {
      week_start = WeeklyGoal.week_start(now).to_time(:utc)
      where(referrer_id:, earned_at: week_start...(week_start + 7.days))
    }

    def self.reward_referrer_of(referee_id, now)
      referral = unsettled.find_by(referee_id:)
      return unless referral

      where(referrer_id: referral.referrer_id).order(:id).lock.ids
      earned = capsule_left?(referral.referrer_id, now)
      referral.update!(earned_at: (now if earned), settled_at: now)
      referral.referrer_id if earned
    end

    def self.capsule_left?(referrer_id, now)
      referrer = Accounts::PlayerById.call(referrer_id)
      referrer && !referrer.removed? && earned_in_week_of(referrer_id, now).count < WEEKLY_CAPSULES
    end

    private_class_method :capsule_left?
  end
end
