require "test_helper"

class InviteLinkPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "show? is allowed to visitor, player, moderator, administrator and denied to the others" do
    allowed = %i[visitor player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), InviteLinkPolicy.new(player_as(role), :invite_link).show?, "show? for #{role}"
    end
  end

  test "create? is allowed to player, moderator, administrator and denied to the others" do
    allowed = %i[player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), InviteLinkPolicy.new(player_as(role), :invite_link).create?, "create? for #{role}"
    end
  end
end
