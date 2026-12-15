require "test_helper"

class DailyPixelPolicyTest < ActiveSupport::TestCase
  def policy_for(role)
    DailyPixelPolicy.new(role == :visitor ? nil : accounts_players(role), :daily_pixel)
  end

  test "a visitor may not see the puzzle, search for a game or answer" do
    assert_not policy_for(:visitor).show?
    assert_not policy_for(:visitor).search?
    assert_not policy_for(:visitor).answer?
  end

  [ :player, :moderator, :administrator ].each do |role|
    test "a #{role} may see the puzzle" do
      assert policy_for(role).show?
    end

    test "a #{role} may search for a game and answer" do
      assert policy_for(role).search?
      assert policy_for(role).answer?
    end
  end
end
