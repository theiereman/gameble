require "test_helper"
require_relative "../../support/decks"
require_relative "../../../app/domains/market/test/support/market_signals"

# A duel between two accounts the market holds for one person moves no rating.
class Game::SeasonTiedRatingsTest < ActiveSupport::TestCase
  include Decks
  include MarketSignals

  test "a duel between tied accounts is not rated" do
    lea, hugo = accounts_players(:player), accounts_players(:moderator)
    tie_accounts!(lea, hugo, "one_way_trades")
    duel = Game::StartPracticeDuel.new.call(player: lea).value!
    duel.seats.find_by!(role: "opponent").update_columns(player_id: hugo.id, mode: "live")
    duel.seats.find_by!(role: "challenger").update_columns(mode: "live")
    duel.update_columns(mode: "live", state: "finished", result: "challenger", ending: "points", ended_at: Time.current)

    assert_equal Dry::Monads::Failure(:not_rated), Game::RateSeasonDuel.new.call(duel_id: duel.id)
    forget_tied_accounts!
    assert Game::RateSeasonDuel.new.call(duel_id: duel.id).success?
  end
end
