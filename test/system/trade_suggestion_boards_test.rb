require "application_system_test_case"
require_relative "../support/custom_sets"
require_relative "../support/game_sets"
require_relative "../support/holdings"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/game_trades"

# A board opened from a suggestion and sent as it is, and Back from the trade it proposes.
class TradeSuggestionBoardsTest < ApplicationSystemTestCase
  include CustomSets
  include GameSets
  include Holdings
  include SteamSignIn
  include Friendships
  include GameTrades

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
    card_ids = Catalog::CardSeasonFacts.call.where(id: [ soldier, @hills, @depths ]).pluck(:card_id)
    Game::AddGoal.new.call(player: @hugo, custom_set: create_custom_set(@hugo, card_ids:).token).value!
    hold(@lea, @depths, 2)
    hold(@lea, @hills, 2)
  end

  def befriend(first, second)
    make_friends(first, second)
  end

  def sign_in(player)
    sign_in_browser(player.steam_id)
  end

  def lea_draft = page.evaluate_script("localStorage.getItem('gameble:trade-draft:#{@hugo.token}:#{@lea.token}')")

  def open_suggestion
    visit new_trade_path(locale: :en)
    find(".trade-suggestion__opener").click
    assert_current_path new_trade_path(locale: :en, friend: @lea.token, take: %w[blue-depths--s1 green-hills--s1])
  end

  test "sending the prefilled board unchanged proposes the suggested cards, and Back leaves the trade for the new trade's screen" do
    sign_in @hugo

    open_suggestion
    assert_selector ".trade-side--friend .trade-card__remove[aria-label='Remove Green Hills']"
    click_on "Send the proposal"

    assert_selector ".toast .toast__title", text: /PROPOSAL SENT/i
    trade = sole_trade
    assert_equal [ [ "request", @hills, 1 ], [ "request", @depths, 1 ] ].sort, trade.items.map { [ it.side, it.card_season_id, it.quantity ] }.sort
    assert_current_path trade_path(locale: :en, token: trade.token)
    eventually("the sent draft is forgotten") { lea_draft.nil? }

    page.go_back
    assert_current_path new_trade_path(locale: :en)
    assert_nil lea_draft
  end
end
