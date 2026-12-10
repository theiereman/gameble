require "test_helper"

class Market::EntrustmentPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "new? is allowed to visitor, player, moderator, administrator and denied to the others" do
    allowed = %i[visitor player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), Market::EntrustmentPolicy.new(player_as(role), :entrustment).new?, "new? for #{role}"
    end
  end

  test "matching? is allowed to visitor, player, moderator, administrator and denied to the others" do
    allowed = %i[visitor player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), Market::EntrustmentPolicy.new(player_as(role), :entrustment).matching?, "matching? for #{role}"
    end
  end

  test "create? is allowed to player, moderator, administrator and denied to the others" do
    allowed = %i[player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), Market::EntrustmentPolicy.new(player_as(role), :entrustment).create?, "create? for #{role}"
    end
  end
end
