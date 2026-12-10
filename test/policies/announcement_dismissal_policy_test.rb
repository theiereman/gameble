require "test_helper"

class AnnouncementDismissalPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "create? is allowed to visitor, player, moderator, administrator and denied to the others" do
    allowed = %i[visitor player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), AnnouncementDismissalPolicy.new(player_as(role), :announcement_dismissal).create?, "create? for #{role}"
    end
  end
end
