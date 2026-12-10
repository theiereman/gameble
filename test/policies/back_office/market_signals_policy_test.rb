require "test_helper"

class BackOffice::MarketSignalsPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "show? is allowed to moderator, administrator and denied to the others" do
    allowed = %i[moderator administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::MarketSignalsPolicy.new(player_as(role), :market_signals).show?, "show? for #{role}"
    end
  end
end
