require "test_helper"

class RarityLegendPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "show? is allowed to player, moderator, administrator and denied to the others" do
    allowed = %i[player moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), RarityLegendPolicy.new(player_as(role), :rarity_legend).show?, "show? for #{role}"
    end
  end
end
