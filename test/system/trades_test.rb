require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/active_titles"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/social_records"

class TradesTest < ApplicationSystemTestCase
  include Holdings
  include ActiveTitles
  include SteamSignIn
  include Friendships
  include SocialRecords

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @max = accounts_players(:administrator)
    @hugo.update!(persona_name: "Hugo")
    @lea.update!(persona_name: "Lea")
    @max.update!(persona_name: "Max")
    @portal = catalog_card_seasons(:portal_one).id
    @depths = catalog_card_seasons(:rare_card_one).id
    [ @lea, @max ].each { befriend(@hugo, it) }
    hold(@hugo, @portal, 4)
    hold(@lea, @depths, 2)
    hold(@max, @depths, 1)
  end

  def befriend(first, second)
    make_friends(first, second)
  end

  def propose(player, recipient, offer:, request:)
    Game::ProposeTrade.new.call(player:, recipient:, offer:, request:).value!
  end

  def sign_in(player)
    sign_in_browser(player.steam_id)
    visit home_path(locale: :en)
  end

  def pick_toggle(title) = find(".trade-picker .trade-pick__toggle[aria-label^='#{title},']")

  def place_picks
    within(".trade-picker") { click_on "Place", exact: true }
    assert_no_selector ".trade-picker", visible: true
  end

  def draft_entries = page.evaluate_script("Object.keys(localStorage).filter((key) => key.startsWith('gameble:trade-draft:'))")

  test "a draft is kept in the browser until it is sent, the friend counters it in place, and accepting plays the swap" do
    hills = catalog_card_seasons(:uncommon_card_one).id
    hold(@lea, hills, 2)
    sign_in @hugo

    visit friends_path(locale: :en)
    within(".friends__friend", text: "Lea") { click_on "Trade" }
    assert_selector ".trade-board .trade-chip--accent", text: /DRAFT/i
    assert_selector ".trade-board__expiry", text: "Valid for 7 days once sent"
    assert_selector "#trade-board-heading:focus"
    assert_selector "button[type=submit][disabled]", text: /Send the proposal/i
    find(".trade-side--friend .trade-add").click
    pick_toggle("Blue Depths").click
    place_picks
    find(".trade-side--own .trade-add").click
    pick_toggle("Portal").click
    place_picks
    within(".trade-side--own") do
      find(".stepper__button--more").click
      assert_selector ".stepper[aria-valuenow='2']"
    end
    assert_equal 1, draft_entries.size

    visit home_path(locale: :en)
    assert_signed_in
    assert_equal 0, trade_count
    visit new_trade_path(locale: :en, friend: @lea.token)
    within(".trade-side--own") { assert_selector ".stepper[aria-label='Copies of Portal'][aria-valuenow='2']" }
    within(".trade-side--friend") { assert_selector ".trade-card__remove[aria-label='Remove Blue Depths']" }
    click_on "Send the proposal"
    assert_selector ".toast", text: /Lea has 7 days to answer/
    assert_selector ".trade-board .trade-chip--accent", text: /WAITING/i
    assert_empty draft_entries
    trade = sole_trade
    assert_equal [ [ "offer", @portal, 2 ], [ "request", @depths, 1 ] ], trade.items.order(:side).map { [ it.side, it.card_season_id, it.quantity ] }

    find(".toast .toast__close").click
    page.go_back
    assert_current_path home_path(locale: :en)
    sign_out
    assert_signed_out
    sign_in @lea
    visit trade_path(token: trade.token, locale: :en)
    page.execute_script("window.stayedOnPage = true")
    within(".trade-board") { click_on "Counter" }
    assert_selector ".trade-side--editing", count: 2
    assert_selector ".trade-board .trade-chip--accent", text: /EDITING/i
    assert_current_path counter_trade_path(token: trade.token, locale: :en)
    assert_selector ".trade-side--own .trade-add:focus"

    click_on "Discard the changes"
    assert_no_selector ".trade-side--editing"
    assert_no_selector "#trade-undo-dialog", visible: true
    assert_current_path trade_path(token: trade.token, locale: :en)

    within(".trade-board") { click_on "Counter" }
    find(".trade-side--own .trade-card__remove[aria-label='Remove Blue Depths']").click
    find(".trade-side--own .trade-add").click
    pick_toggle("Green Hills").click
    place_picks
    click_on "Discard the changes"
    within("#trade-undo-dialog") { click_on "Keep editing" }
    assert_no_selector "#trade-undo-dialog", visible: true
    within(".trade-side--own") { assert_selector ".trade-card__remove[aria-label='Remove Green Hills']" }
    click_on "Discard the changes"
    within("#trade-undo-dialog") { click_on "Discard the changes" }
    assert_no_selector ".trade-side--editing"
    within(".trade-side--own") { assert_selector ".card", text: /Blue Depths/i }
    assert_selector ".trade-board .trade-chip--alert", text: /YOUR TURN/i
    assert_empty draft_entries
    assert page.evaluate_script("window.stayedOnPage === true"), "the counter-proposal opened and closed in place"

    within(".trade-board") { click_on "Counter" }
    find(".trade-side--own .trade-card__remove[aria-label='Remove Blue Depths']").click
    find(".trade-side--own .trade-add").click
    pick_toggle("Green Hills").click
    place_picks
    click_on "Send the counter-proposal"
    assert_selector ".trade-board", text: "Waiting for Hugo's answer."
    assert_selector ".toast", text: /Hugo has 7 days to answer/
    assert_empty draft_entries

    find(".toast .toast__close").click
    sign_out
    assert_signed_out
    sign_in @hugo
    visit trade_path(token: trade.token, locale: :en)
    within(".trade-board") { click_on "Accept" }
    assert_selector ".trade-board .trade-chip--lime", text: /DONE/i
    assert_selector ".trade-board__message:focus", text: "Trade done."
    within(".trade-side--own") do
      assert_selector ".card", text: /Green Hills/i
      assert_selector ".trade-card__new", text: /NEW/i
    end
    within(".trade-side--friend") { assert_selector ".card", text: /Portal/i }
  end
end
