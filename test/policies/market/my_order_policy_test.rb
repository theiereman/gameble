require "test_helper"

class Market::MyOrderPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "show? is allowed to player, moderator, administrator and denied to the others" do
    allowed = %i[player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), Market::MyOrderPolicy.new(player_as(role), :my_order).show?, "show? for #{role}"
    end
  end
end
