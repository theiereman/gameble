require "test_helper"

class Market::BuyerPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "show? is allowed to player, moderator, administrator and denied to the others" do
    allowed = %i[player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), Market::BuyerPolicy.new(player_as(role), :buyer).show?, "show? for #{role}"
    end
  end
end
