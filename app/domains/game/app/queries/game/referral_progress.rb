module Game
  module ReferralProgress
    Progress = Data.define(:earned, :cap)

    def self.call(player, now: Time.current)
      Progress.new(
        earned: Referral.rewarded_in_week_of(player.id, now).count,
        cap: Referral::WEEKLY_CAPSULES
      )
    end
  end
end
