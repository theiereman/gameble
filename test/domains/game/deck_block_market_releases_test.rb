require "test_helper"
require_relative "../../support/decks"
require_relative "../../support/market_auctions"
require_relative "../../support/market"
require_relative "../../support/deck_block_scenario"

# A listing, cancelled or sold, releases its own copy and the deck keeps its card.
class Game::DeckBlockMarketReleasesTest < ActiveSupport::TestCase
  include Decks
  include MarketAuctions
  include MarketSettings
  include DeckBlockScenario

  def list
    settings = open_market!(first_opened_at: 1.day.ago)
    fund!(@player, 1_000_000)
    Catalog::CardSeason.where(id: @card).update_all(rarity: Catalog::Rarity::TIERS.key(:rare))
    Game::Market::ListCard.new.call(player: @player, card_season_id: @card, starting_price: settings.minimum_price(:rare),
      duration_hours: settings.duration_short_hours, settings_token: settings.token).value!
  end

  test "a cancelled listing frees only its copy" do
    listing = list
    assert_equal 1, reserved_copies_of(@player, @card)

    assert Game::Market::CancelListing.new.call(player: @player, listing_id: listing.id).success?

    assert_deck_block_kept
  end

  test "a sold listing takes its copy, and the deck keeps the other" do
    listing = list
    buyer = @friend
    fund!(buyer, 1_000_000)
    lead!(listing, buyer, listing.starting_price * 2)

    travel_to(listing.ends_at + 1.minute) do
      assert Game::Market::CloseAuction.new.call(player: @player, listing_id: listing.id).success?
    end

    assert_equal "sold", listing.reload.status
    assert_equal 1, Game::Holding.find_by!(player_id: @player.id, card_season_id: @card).quantity
    assert_deck_block_kept
  end
end
