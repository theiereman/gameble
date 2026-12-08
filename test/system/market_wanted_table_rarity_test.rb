require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../support/market_auctions"
require_relative "../support/market_listings"
require_relative "../support/market_orders"

# The Confier wanted table lists only what the market sells: a Rare and above is auctioned or entrusted, an order backs the auction,
# and a Common or an Uncommon never reaches it.
class MarketWantedTableRaritySystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include Holdings
  include MarketAuctions
  include MarketListings
  include MarketOrders
  include MarketSettings

  setup do
    @seller = accounts_players(:player)
    @buyer = accounts_players(:moderator)
    @rare = catalog_card_seasons(:rare_card_one)
    @epic = catalog_card_seasons(:portal_one)
    @uncommon = catalog_card_seasons(:uncommon_card_one)
    Game::Market::Settings.delete_all
    open_market!(first_opened_at: 1.day.ago)
    fund!(@seller, 1_000)
    fund!(@buyer, 10_000)
    [ @rare, @epic, @uncommon ].each { hold(@seller, it.id, 1) }
    sign_in_browser(@seller.steam_id)
  end

  def ref(card_season) = "#{card_season.card.slug}:#{card_season.season.number}"

  def open_table(*cards) = visit new_market_wanted_choice_path(locale: :en, selection: cards.map { "#{ref(it)}=1" }.join(","))

  def line(card_season) = find(".wanted-line[data-ref='#{ref(card_season)}']")

  test "an Uncommon set apart draws no line, even with an order placed on it before, and alone leads back to the market" do
    order!(@buyer, @uncommon, 900)
    order!(@buyer, @rare, 700)
    open_table(@uncommon, @rare)

    assert_selector ".wanted-line", count: 1
    assert_selector ".wanted-line[data-ref='#{ref(@rare)}']"
    assert_no_text "Green Hills"

    open_table(@uncommon)
    assert_current_path market_path(locale: :en)
    assert_equal 1, Game::Holding.find_by!(player_id: @seller.id, card_season_id: @uncommon.id).quantity
  end

  test "a Rare line has two choices, opens its auction at the lowest order and the order leads it" do
    order = order!(@buyer, @rare, 700)
    open_table(@rare)

    within(line(@rare)) do
      assert_no_selector "input[value=order]", visible: :all
      assert_selector "input[type=radio][name$='[choice]']", count: 2, visible: :all
      assert_selector "input[value=auction]:checked", visible: :all
      assert_selector :field, name: /starting_price/, with: "700"
    end
    click_on "VALIDATE MY CHOICE"

    assert_text "Your choice is applied"
    listing = Game::Market::Listing.find_by!(seller: @seller)
    assert_equal [ "bid", @buyer.id, 700 ], [ order.reload.status, listing.leader_id, listing.current_price ]
  end

  test "with one sale slot left the second line is drawn to entrust, and a second auction is named too many, then refused on its line" do
    4.times { listing!(seller: @seller, card_season: @rare) }
    Game::Market::Wanted.insert_all([ @rare, @epic ].map { { player_id: @buyer.id, card_id: it.card_id, reason: "goal", rarities: nil } })
    open_table(@epic, @rare)

    within(line(@epic)) { assert_selector "input[value=auction]:checked", visible: :all }
    within(line(@rare)) { assert_selector "input[value=entrust]:checked", visible: :all }
    assert_no_selector ".wanted-dock [data-wanted-dock-target=slots]"

    within(line(@rare)) { find("label", text: "AUCTION").click }
    assert_selector ".wanted-dock [data-wanted-dock-target=slots]", text: "1 auction too many for your sale slots: entrust it or free a slot."
    click_on "VALIDATE THE 2 CHOICES"

    within(line(@rare)) do
      assert_selector ".wanted-line__refusal", text: "All your sale slots are taken: a sale that ends, is cancelled or is withdrawn frees one."
    end
    assert_selector "#wanted-dock-refusal", text: "Some choices need fixing. Nothing was listed or entrusted."
    assert_equal 4, Game::Market::Listing.where(seller: @seller).count
  end
end
