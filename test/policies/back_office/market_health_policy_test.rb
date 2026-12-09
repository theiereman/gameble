require "test_helper"

class BackOffice::MarketHealthPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "show? is allowed to moderator, administrator and denied to the others" do
    allowed = %i[moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::MarketHealthPolicy.new(player_as(role), :market_health).show?, "show? for #{role}"
    end
  end
end
