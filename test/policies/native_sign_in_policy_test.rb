require "test_helper"

class NativeSignInPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "show? is allowed to visitor, player, moderator, administrator and denied to the others" do
    allowed = %i[visitor player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), NativeSignInPolicy.new(player_as(role), :native_sign_in).show?, "show? for #{role}"
    end
  end

  test "create? is allowed to visitor, player, moderator, administrator and denied to the others" do
    allowed = %i[visitor player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), NativeSignInPolicy.new(player_as(role), :native_sign_in).create?, "create? for #{role}"
    end
  end
end
