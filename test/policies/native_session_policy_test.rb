require "test_helper"

class NativeSessionPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "create? is allowed to visitor, player, moderator, administrator and denied to the others" do
    allowed = %i[visitor player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), NativeSessionPolicy.new(player_as(role), :native_session).create?, "create? for #{role}"
    end
  end
end
