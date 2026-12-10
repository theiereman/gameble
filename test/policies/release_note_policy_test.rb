require "test_helper"

class ReleaseNotePolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "index? is allowed to player, moderator, administrator and denied to the others" do
    allowed = %i[player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), ReleaseNotePolicy.new(player_as(role), :release_note).index?, "index? for #{role}"
    end
  end
end
