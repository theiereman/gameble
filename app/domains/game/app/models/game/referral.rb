module Game
  class Referral < ApplicationRecord
    self.table_name = "game_referrals"

    WEEKLY_CAPSULES = 3
    NEWCOMER_WINDOW = 1.day

    scope :unsettled, -> { where(settled_at: nil) }
    scope :rewarded_in_week_of, ->(referrer_id, now) {
      week_start = WeeklyGoal.week_start(now).to_time(:utc)
      where(referrer_id:).where.not(pack_id: nil).where(settled_at: week_start...(week_start + 7.days))
    }

    def self.reward_referrer_of(referee_id, now, random: SecureRandom)
      referral = unsettled.find_by(referee_id:)
      pool = referral && DrawPool.current
      return unless pool

      where(referrer_id: referral.referrer_id).order(:id).lock.ids
      pack = grant_capsule(referral.referrer_id, pool, now, random) if capsule_left?(referral.referrer_id, now)
      referral.update!(pack_id: pack&.id, settled_at: now)
    end

    def self.capsule_left?(referrer_id, now)
      referrer = Accounts::PlayerById.call(referrer_id)
      referrer && !referrer.removed? && rewarded_in_week_of(referrer_id, now).count < WEEKLY_CAPSULES
    end

    def self.grant_capsule(referrer_id, pool, now, random)
      Pack.create!(Pack.row(player_id: referrer_id, kind: :reward, season_id: pool.season_id, available_at: now,
        card_season_ids: RewardDraw.cards(pool:, random:)))
    end

    private_class_method :capsule_left?, :grant_capsule
  end
end
