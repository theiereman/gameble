require "test_helper"

class ProfileAvatarPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "update? is allowed to player, moderator, administrator and denied to the others" do
    allowed = %i[player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), ProfileAvatarPolicy.new(player_as(role), :profile_avatar).update?, "update? for #{role}"
    end
  end
end
