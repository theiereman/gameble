module Game
  module ReferralProgress
    Progress = Data.define(:earned, :cap, :waiting)

    def self.call(player, now: Time.current)
      Progress.new(
        earned: Referral.earned_in_week_of(player.id, now).count,
        cap: Referral::WEEKLY_CAPSULES,
        waiting: Referral.waiting.where(referrer_id: player.id).count
      )
    end
  end
end
