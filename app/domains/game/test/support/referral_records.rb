module ReferralRecords
  def waiting_referral!(referrer, referee: nil, earned_at: 1.hour.ago)
    Game::Referral.create!(referrer_id: referrer.id, referee_id: referee&.id, earned_at:, settled_at: earned_at)
  end

  def delete_referrals!(referrer) = Game::Referral.where(referrer_id: referrer.id).delete_all
end
