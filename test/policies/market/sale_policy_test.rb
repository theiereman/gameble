require "test_helper"

class Market::SalePolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "new? is allowed to visitor, player, moderator, administrator and denied to the others" do
    allowed = %i[visitor player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), Market::SalePolicy.new(player_as(role), :sale).new?, "new? for #{role}"
    end
  end

  test "create? is allowed to player, moderator, administrator and denied to the others" do
    allowed = %i[player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), Market::SalePolicy.new(player_as(role), :sale).create?, "create? for #{role}"
    end
  end
end
