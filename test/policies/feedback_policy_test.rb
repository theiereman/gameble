require "test_helper"

class FeedbackPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "new? is allowed to player, moderator, administrator and denied to the others" do
    allowed = %i[player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), FeedbackPolicy.new(player_as(role), :feedback).new?, "new? for #{role}"
    end
  end

  test "create? is allowed to player, moderator, administrator and denied to the others" do
    allowed = %i[player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), FeedbackPolicy.new(player_as(role), :feedback).create?, "create? for #{role}"
    end
  end
end
