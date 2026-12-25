require "test_helper"

class MissionCapsulePolicyTest < ActiveSupport::TestCase
  def policy_for(role)
    MissionCapsulePolicy.new(role == :visitor ? nil : accounts_players(role), :mission_capsule)
  end

  test "a visitor may not collect a mission's capsule" do
    assert_not policy_for(:visitor).create?
  end

  [ :player, :moderator, :administrator ].each do |role|
    test "a #{role} may collect a mission's capsule" do
      assert policy_for(role).create?
    end
  end
end
