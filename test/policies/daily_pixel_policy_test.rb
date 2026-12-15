require "test_helper"

class DailyPixelPolicyTest < ActiveSupport::TestCase
  def policy_for(role)
    DailyPixelPolicy.new(role == :visitor ? nil : accounts_players(role), :daily_pixel)
  end

  test "a visitor may not see the puzzle" do
    assert_not policy_for(:visitor).show?
  end

  [ :player, :moderator, :administrator ].each do |role|
    test "a #{role} may see the puzzle" do
      assert policy_for(role).show?
    end
  end
end
