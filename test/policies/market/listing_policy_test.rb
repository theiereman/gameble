require "test_helper"

class Market::ListingPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "show? is allowed to visitor, player, moderator, administrator and denied to the others" do
    allowed = %i[visitor player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), Market::ListingPolicy.new(player_as(role), :listing).show?, "show? for #{role}"
    end
  end
end
