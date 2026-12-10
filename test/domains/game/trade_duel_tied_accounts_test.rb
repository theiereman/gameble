require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"
require_relative "../../support/holdings"
require_relative "../../support/trade_duel_scenario"

class Game::TradeDuelTiedAccountsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include ShootingDuels
  include Holdings
  include TradeDuelScenario

  test "a tied pair cannot play it" do
    low, high = [ @lea.id, @hugo.id ].minmax
    Game::Market::TiedAccount.create!(low_account_id: low, high_account_id: high, signal: "one_way_trades", facts: {}, refreshed_at: Time.current)

    assert_equal Dry::Monads::Failure(:stake_unavailable), challenge
  end
end
