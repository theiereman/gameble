require "test_helper"
require_relative "../../catalog/test/support/season_records"
require_relative "../../catalog/test/support/card_seasons"

# Game::PioneerOf: who first discovered one edition of a card (a
# card-season), for the card detail's pioneer row.
class Game::PioneerOfTest < ActiveSupport::TestCase
  include SeasonRecords
  include CardSeasons

  setup do
    @portal_one = catalog_card_seasons(:portal_one)
  end

  test "the first discoverer and the date, in one query" do
    pioneer = nil
    assert_queries_count(1) { pioneer = Game::PioneerOf.call(@portal_one.id) }
    assert_equal accounts_players(:banned), pioneer.player
    assert_equal game_first_discoveries(:portal_one).discovered_at, pioneer.discovered_at
  end

  test "each edition of a card has its own pioneer, whichever season is published" do
    season = published_season!(number: 2)
    newer = insert_card_seasons!([ { card_id: @portal_one.card_id, season_id: season.id, prestige_score: 0.5, rating: 90, rarity: 5, number: 1 } ]).sole
    assert_nil Game::PioneerOf.call(newer)

    Game::FirstDiscovery.create!(card_season_id: newer, player_id: accounts_players(:player).id, discovered_at: Time.current)
    assert_equal accounts_players(:player), Game::PioneerOf.call(newer).player
    assert_equal accounts_players(:banned), Game::PioneerOf.call(@portal_one.id).player
  end

  test "an edition with no discovery has no pioneer" do
    Game::FirstDiscovery.delete_all
    assert_nil Game::PioneerOf.call(@portal_one.id)
  end
end
