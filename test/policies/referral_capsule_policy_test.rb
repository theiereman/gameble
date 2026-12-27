require "test_helper"

class ReferralCapsulePolicyTest < ActiveSupport::TestCase
  def policy_for(role)
    ReferralCapsulePolicy.new(role == :visitor ? nil : accounts_players(role), :referral_capsule)
  end

  test "a visitor may not collect referral capsules" do
    assert_not policy_for(:visitor).create?
  end

  [ :player, :moderator, :administrator ].each do |role|
    test "a #{role} may collect referral capsules" do
      assert policy_for(role).create?
    end
  end
end
