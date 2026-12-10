require "test_helper"

class Market::OrderCancellationPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "create? is allowed to player, moderator, administrator and denied to the others" do
    allowed = %i[player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), Market::OrderCancellationPolicy.new(player_as(role), :order_cancellation).create?, "create? for #{role}"
    end
  end
end
