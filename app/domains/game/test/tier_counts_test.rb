require "test_helper"
require "support/holdings"
require_relative "../../catalog/test/support/season_records"
require_relative "../../catalog/test/support/edition_records"

# Game::TierCounts: the copies a player holds per rarity tier, every
# edition counted, for the rarity legend's copies.
class Game::TierCountsTest < ActiveSupport::TestCase
  include Holdings
  include SeasonRecords
  include EditionRecords

  setup do
    @player = accounts_players(:player)
  end

  test "the copies held per tier, in one query" do
    hold(@player, catalog_card_seasons(:common_card_one).id, 3)
    hold(@player, catalog_card_seasons(:uncommon_card_one).id, 1)
    hold(@player, catalog_card_seasons(:portal_one).id, 2)
    hold(@player, catalog_card_seasons(:legendary_card_one).id, 0)
    hold(accounts_players(:moderator), catalog_card_seasons(:rare_card_one).id, 4)

    result = nil
    assert_queries_count(1) { result = Game::TierCounts.call(@player) }
    assert_equal({ 1 => 3, 2 => 1, 3 => 0, 4 => 2, 5 => 0 }, result)
  end

  test "zeros, without a query, for a visitor" do
    assert_queries_count(0) { assert_equal({ 1 => 0, 2 => 0, 3 => 0, 4 => 0, 5 => 0 }, Game::TierCounts.call(nil)) }
  end

  test "every edition counts, at the rarity it was minted in: publishing a season changes nothing" do
    hold(@player, catalog_card_seasons(:common_card_one).id, 3)
    newer = draft_season!
    reprint = edition!(card: catalog_cards(:common_card), season: newer, prestige_score: 0.5, rating: 90, rarity: :rare, number: 1)
    Game::Holding.create!(player_id: @player.id, card_season_id: reprint.id, quantity: 2)
    newer.update!(status: :published, published_at: Time.current)

    assert_equal({ 1 => 3, 2 => 0, 3 => 2, 4 => 0, 5 => 0 }, Game::TierCounts.call(@player))
  end
end
