require "test_helper"

class CustomSetSharePolicyTest < ActiveSupport::TestCase
  test "only a signed-in player shows, hides, follows or unfollows a set" do
    { nil => false, accounts_players(:player) => true }.each do |player, allowed|
      assert_equal allowed, CustomSetSharePolicy.new(player, :custom_set_share).create?
      assert_equal allowed, CustomSetSharePolicy.new(player, :custom_set_share).destroy?
      assert_equal allowed, CustomSetFollowPolicy.new(player, :custom_set_follow).create?
      assert_equal allowed, CustomSetFollowPolicy.new(player, :custom_set_follow).destroy?
    end
  end
end
