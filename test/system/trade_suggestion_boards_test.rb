require "application_system_test_case"
require_relative "../support/custom_sets"
require_relative "../support/game_sets"
require_relative "../support/holdings"
require_relative "../support/steam_sign_in"

# A board opened from a suggestion: looking writes nothing, the first change
# or send makes it the friend's stored draft at the friend's plain address.
class TradeSuggestionBoardsTest < ApplicationSystemTestCase
  include CustomSets
  include GameSets
  include Holdings
  include SteamSignIn

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @hugo.update!(persona_name: "Hugo")
    @lea.update!(persona_name: "Lea")
    befriend(@hugo, @lea)
    soldier = catalog_card_seasons(:common_card_one).id
    @hills = catalog_card_seasons(:uncommon_card_one).id
    @depths = catalog_card_seasons(:rare_card_one).id
    hold(@hugo, soldier)
    hold(@hugo, catalog_card_seasons(:portal_one).id, 2)
    card_ids = Catalog::CardSeason.where(id: [ soldier, @hills, @depths ]).pluck(:card_id)
    Game::AddGoal.new.call(player: @hugo, custom_set: create_custom_set(@hugo, card_ids:).token).value!
    hold(@lea, @depths, 2)
    hold(@lea, @hills, 2)
  end

  def befriend(first, second)
    low, high = [ first.id, second.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
  end

  def sign_in(player)
    sign_in_browser(player.steam_id)
  end

  def lea_draft = page.evaluate_script("localStorage.getItem('gameble:trade-draft:#{@hugo.token}:#{@lea.token}')")

  def store_draft_for_lea
    visit new_trade_path(locale: :en, friend: @lea.token)
    find(".trade-side--own .trade-add").click
    find(".trade-picker .trade-pick__toggle[aria-label^='Portal,']").click
    within(".trade-picker") { click_on "Place", exact: true }
    assert_no_selector ".trade-picker", visible: true
    eventually("the draft for Lea is stored") { lea_draft.present? }
    lea_draft
  end

  def open_suggestion
    visit trades_path(locale: :en)
    find(".trade-suggestion__opener").click
    assert_current_path new_trade_path(locale: :en, friend: @lea.token, take: %w[blue-depths--s1 green-hills--s1])
  end

  test "a friend whose board is stored as a draft leaves the suggestions of the trade list" do
    sign_in @hugo
    visit trades_path(locale: :en)
    assert_selector ".trade-suggestion", count: 1

    store_draft_for_lea
    visit trades_path(locale: :en)

    assert_no_selector ".trade-suggestions"
  end

  test "sending the prefilled board unchanged proposes the suggested cards, and Back leaves the trade for the trades screen" do
    sign_in @hugo

    open_suggestion
    assert_selector ".trade-side--friend .trade-card__remove[aria-label='Remove Green Hills']"
    click_on "Send the proposal"

    assert_selector ".toast .toast__title", text: /PROPOSAL SENT/i
    trade = Game::Trade.sole
    assert_equal [ [ "request", @hills, 1 ], [ "request", @depths, 1 ] ].sort, trade.items.map { [ it.side, it.card_season_id, it.quantity ] }.sort
    assert_current_path trade_path(locale: :en, token: trade.token)
    eventually("the sent draft is forgotten") { lea_draft.nil? }

    page.go_back
    assert_current_path trades_path(locale: :en)
    assert_nil lea_draft
  end

  test "a prefilled board whose card lies far down the friend's large collection keeps its line" do
    season, cards = published_cards(80)
    hold_all(@lea, cards, quantity: 2)
    far_key = "#{Catalog::CardSeason.joins(:card).where(id: cards[60]).pick("catalog_cards.slug")}--s#{season.number}"
    sign_in @hugo

    visit new_trade_path(locale: :en, friend: @lea.token, take: [ far_key ])

    within(".trade-side--friend") do
      assert_selector ".trade-card .card", text: /Seed 60/i
      assert_selector ".trade-card__remove[aria-label='Remove Seed 60']"
    end
    assert_selector "button[type=submit]:not([disabled])", text: /Send the proposal/i
  end
end
