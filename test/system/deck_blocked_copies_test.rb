require "application_system_test_case"
require_relative "../support/market"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"

class DeckBlockedCopiesSystemTest < ApplicationSystemTestCase
  include MarketSettings
  include SteamSignIn
  include Decks

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @lea.update!(persona_name: "Lea")
    low, high = [ @hugo.id, @lea.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
    @portal = catalog_card_seasons(:portal_one)
    Game::Holding.create!(player_id: @hugo.id, card_season_id: @portal.id, quantity: 1, reserved: 0)
    Game::Holding.create!(player_id: @lea.id, card_season_id: catalog_card_seasons(:rare_card_one).id, quantity: 1, reserved: 0)
    rank([ @portal.id ])
    deck = Game::Deck.create!(player_id: @hugo.id, name: "Vieux briscards")
    Game::DeckCard.create!(deck_id: deck.id, card_season_id: @portal.id, card_id: @portal.card_id, slot: 1)
  end

  def sign_in_hugo
    sign_in_browser(@hugo.steam_id)
  end

  test "a decked card can be placed on the trade board, its deck named on the pick" do
    sign_in_hugo
    visit new_trade_path(locale: :en, friend: @lea.token)

    find(".trade-side--own .trade-add").click
    within(".trade-picker") do
      assert_selector ".trade-pick[data-key='portal--s1'] .deck-holding__names", text: "In: Vieux briscards"
      assert_no_selector ".trade-pick[data-key='portal--s1'] .deck-holding button"
      find(".trade-pick__toggle[aria-label^='Portal,']:not([aria-disabled])").click
      click_on "Place", exact: true
    end
    within(".trade-side--own.trade-side--editing") do
      assert_selector ".trade-card[data-key='portal--s1']"
    end
  end

  test "selling and entrusting offer the decked card, with its deck named while selling" do
    open_market!
    sign_in_hugo

    visit new_market_entrustment_path(locale: :en, filter: { query: "" })
    assert_selector ".entrust-cell[data-ref='portal:1']"

    visit new_market_sale_path(locale: :en)
    assert_selector ".sale-cell[data-ref='portal:1']:not([aria-disabled]) .sale-cell__decks", text: "In: Vieux briscards"
    find(".sale-cell[data-ref='portal:1']").click
    assert_selector "#listing-form[data-chosen='true']"
  end
end
