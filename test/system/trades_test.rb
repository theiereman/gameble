require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/active_titles"

class TradesTest < ApplicationSystemTestCase
  include Holdings
  include ActiveTitles
  include SteamSignIn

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
    low, high = [ first.id, second.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
  end

  def propose(player, recipient, offer:, request:)
    Game::ProposeTrade.new.call(player:, recipient:, offer:, request:).value!
  end

  def sign_in(player)
    sign_in_browser(player.steam_id)
    visit home_path(locale: :en)
  end

  test "on a desktop a player answers two trades and the badge falls" do
    from_lea = propose(@lea, @hugo, offer: { @depths => 1 }, request: { @portal => 2 })
    propose(@max, @hugo, offer: { @depths => 1 }, request: { @portal => 1 })
    Game::KeepExchangesTab.new.call(player: @hugo, tab: "friends").value!
    sign_in @hugo

    assert_selector ".hub-menu a.menu-item .menu-item__badge--alert", text: "2"
    find(".hub-menu a.menu-item[aria-keyshortcuts='3']").click
    assert_current_path trades_path(locale: :en)

    assert_selector ".trades__group", text: /WAITING FOR YOU/i
    assert_selector ".trade-row", count: 2
    assert_selector ".trades__list", visible: true
    assert_selector ".trade-board", visible: true

    find(".trade-row", text: /LEA/i).click
    assert_selector ".trade-board__title", text: "Trade with Lea"
    within(".trade-board") { click_on "Accept" }
    assert_selector ".trade-board .trade-chip--lime", text: /DONE/i

    find(".trade-row", text: /MAX/i).click
    within(".trade-board") { click_on "Counter" }
    assert_selector ".trade-side--editing", count: 2
    within(".trade-side--own") do
      assert_selector ".stepper[aria-valuenow='1'][aria-valuemax='2']"
      find(".stepper__button--more").click
      assert_selector ".stepper[aria-valuenow='2']"
    end
    click_on "Send the counter-proposal"
    assert_selector ".toast", text: /Max has 7 days to answer/
    assert_selector ".trade-board .trade-chip--accent", text: /WAITING/i

    visit home_path(locale: :en)
    assert_selector ".hub-menu a.menu-item #menu-trades-badge", visible: :all
    assert_no_selector "#menu-trades-badge .menu-item__badge", visible: :all
    assert_equal "accepted", Game::Trade.find(from_lea.id).status
  end

  def pick_toggle(title) = find(".trade-picker .trade-pick__toggle[aria-label^='#{title},']")

  def choose_rarities(*rarities, choose: true)
    within(".trade-picker") { click_on "Filters" }
    within("#trade-picker-filter-sheet") do
      rarities.each { choose ? check(it, allow_label_click: true) : uncheck(it, allow_label_click: true) }
      find(".modal__close").click
    end
    assert_no_selector "#trade-picker-filter-sheet", visible: true
  end

  def place_picks
    within(".trade-picker") { click_on "Place", exact: true }
    assert_no_selector ".trade-picker", visible: true
  end

  test "on a desktop the picker places cards and quantities on both sides, within the limits" do
    soldier, hills, crown = %i[common_card_one uncommon_card_one legendary_card_one].map { catalog_card_seasons(it).id }
    hold(@hugo, soldier, 1)
    hold(@hugo, crown, 1)
    [ soldier, crown, @portal ].each { hold(@lea, it, 1) }
    hold(@lea, hills, 3)
    propose(@hugo, @max, offer: { crown => 1, @portal => 1 }, request: { @depths => 1 })
    trade = propose(@lea, @hugo, offer: { @depths => 1 }, request: { @portal => 2 })
    sign_in @hugo

    visit counter_trade_path(token: trade.token, locale: :en)
    within(".trade-side--own") { assert_selector ".stepper[aria-valuenow='2'][aria-valuemax='3']" }

    find(".trade-side--own .trade-add").click
    assert_selector "#trade-picker-title", text: /Place my cards/i
    assert_selector ".trade-pick__toggle[aria-label='Portal, 4 copies, 1 reserved in another trade'][aria-pressed='true']"
    within(".trade-pick", text: /×4/) do
      assert_selector ".trade-pick__reserved", text: /Reserved/i
      assert_selector ".stepper[aria-valuemax='3']"
    end
    crown_toggle = pick_toggle("Golden Crown")
    assert_equal "true", crown_toggle["aria-disabled"]
    assert_selector ".trade-pick__card--unavailable .trade-pick__reserved", text: /Reserved/i
    crown_toggle.click
    assert_equal "false", crown_toggle["aria-pressed"]
    pick_toggle("Tin Soldier").click
    assert_selector ".trade-picker__count", text: "2 cards · 3 copies (4 cards at most)"
    place_picks
    assert_no_selector ".trade-picker"
    within(".trade-side--own") do
      assert_selector ".trade-card__remove", count: 2
      assert_selector ".trade-side__count", text: "2 cards · 3 copies"
    end

    find(".trade-side--friend .trade-add").click
    assert_selector "#trade-picker-title", text: /Choose from Lea's collection/i
    pick_toggle("Green Hills").click
    within(".trade-pick", text: /×3/) { find(".stepper__button--more").click }
    assert_selector ".trade-picker .stepper[aria-valuenow='2'][aria-valuemax='3']"
    pick_toggle("Tin Soldier").click
    pick_toggle("Golden Crown").click
    pick_toggle("Portal").click
    assert_selector ".trade-picker__refusal", text: /4 cards at most · Remove a card before placing another\./i
    assert_equal "false", pick_toggle("Portal")["aria-pressed"]
    pick_toggle("Golden Crown").click
    place_picks
    within(".trade-side--friend") do
      assert_selector ".trade-card__remove", count: 3
      find(".trade-card__remove[aria-label='Remove Tin Soldier']").click
      assert_selector ".trade-card__remove", count: 2
    end

    click_on "Send the counter-proposal"
    assert_selector ".trade-board", text: "Waiting for Lea's answer."
    assert_selector ".toast", text: /Lea has 7 days to answer/
    trade.reload
    assert_equal @hugo.id, trade.proposer_id
    assert_equal({ "offer" => [ [ soldier, 1 ], [ @portal, 2 ] ].sort, "request" => [ [ hills, 2 ], [ @depths, 1 ] ].sort },
      trade.items.group_by(&:side).transform_values { |items| items.map { [ it.card_season_id, it.quantity ] }.sort })
  end

  test "the picker filters its cards by title and rarity without touching the selection" do
    soldier, hills, crown = %i[common_card_one uncommon_card_one legendary_card_one].map { catalog_card_seasons(it).id }
    [ soldier, hills, crown, @portal ].each { hold(@lea, it, 1) }
    trade = propose(@lea, @hugo, offer: { @depths => 1 }, request: { @portal => 2 })
    sign_in @hugo
    visit counter_trade_path(token: trade.token, locale: :en)

    find(".trade-side--friend .trade-add").click
    assert_selector ".trade-pick", count: 5
    pick_toggle("Tin Soldier").click

    fill_in "Search by title", with: "PORT"
    assert_selector ".trade-pick", count: 1
    assert_selector ".trade-pick__toggle[aria-label^='Portal,']"
    assert_selector ".trade-picker__results", text: "1 card shown."
    assert_selector ".trade-picker__count", text: "2 cards · 2 copies (4 cards at most)"

    fill_in "Search by title", with: ""
    choose_rarities "Legendary", "Common"
    assert_selector ".trade-pick", count: 2
    assert_selector ".trade-pick__toggle[aria-label^='Golden Crown,']"
    assert_selector ".trade-pick__toggle[aria-label^='Tin Soldier,'][aria-pressed='true']"

    fill_in "Search by title", with: "portal"
    assert_no_selector ".trade-pick"
    assert_selector ".trade-picker__empty", text: /No card matches/
    assert_selector ".trade-picker__results", text: "No card shown."
    assert_selector ".trade-picker__count", text: "2 cards · 2 copies (4 cards at most)"

    click_on "Clear filters"
    assert_selector ".trade-pick", count: 5
    assert_equal "", find_field("Search by title").value
    assert_selector ".trade-picker input[type=search]:focus"
    assert_no_selector ".trade-picker__clear"

    choose_rarities "Legendary", "Common"
    assert_selector ".trade-pick", count: 2
    pick_toggle("Tin Soldier").send_keys(:arrow_right, :arrow_left)
    assert_selector ".trade-pick__toggle:focus[aria-label^='Tin Soldier,']"
    page.active_element.send_keys(:end)
    assert_selector ".trade-pick:last-child .trade-pick__toggle[tabindex='0']"
    choose_rarities "Legendary", "Common", choose: false
    assert_selector ".trade-pick", count: 5
    place_picks
    within(".trade-side--friend") { assert_selector ".trade-card__remove[aria-label='Remove Tin Soldier']" }
  end

  test "the board and its picker work by keyboard" do
    soldier = catalog_card_seasons(:common_card_one).id
    hold(@hugo, soldier, 3)
    trade = propose(@lea, @hugo, offer: { @depths => 1 }, request: { @portal => 2 })
    sign_in @hugo
    visit counter_trade_path(token: trade.token, locale: :en)

    assert_selector ".trade-side--own .trade-add"
    assert_selector ".trade-side--own .trade-add:focus"
    page.active_element.send_keys(:enter)
    assert_selector ".trade-picker"
    assert_selector ".trade-pick__toggle:focus[aria-label^='Portal,']"
    page.active_element.send_keys(:arrow_left)
    assert_selector ".trade-pick__toggle:focus[aria-label^='Tin Soldier,']"
    page.active_element.send_keys(:enter)
    assert_selector ".trade-pick__toggle[aria-label^='Tin Soldier,'][aria-pressed='true']"
    page.active_element.send_keys(:tab)
    assert_selector "[role=spinbutton]:focus"
    page.active_element.send_keys(:arrow_up)
    assert_selector ".trade-picker .stepper[aria-label='Copies of Tin Soldier'][aria-valuenow='2']"
    page.active_element.send_keys(:tab, :tab)
    assert_selector ":focus", text: /\APlace\z/i
    page.active_element.send_keys(:enter)

    assert_no_selector ".trade-picker"
    assert_selector ".trade-side--own .trade-add:focus"
    within(".trade-side--own") { assert_selector ".stepper[aria-label='Copies of Tin Soldier'][aria-valuenow='2']" }

    find(".trade-side--own .trade-add").send_keys(:enter)
    assert_selector ".trade-picker"
    page.active_element.send_keys(:enter)
    page.active_element.send_keys(:escape)
    assert_no_selector ".trade-picker"
    assert_selector ".trade-side--own .trade-add:focus"
    within(".trade-side--own") { assert_selector ".trade-card__remove", count: 2 }

    find(".trade-side--own .trade-card__remove[aria-label='Remove Portal']").send_keys(:enter)
    assert_selector ".trade-card__remove[aria-label='Remove Tin Soldier']:focus"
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
    assert_equal 0, Game::Trade.count
    visit new_trade_path(locale: :en, friend: @lea.token)
    within(".trade-side--own") { assert_selector ".stepper[aria-label='Copies of Portal'][aria-valuenow='2']" }
    within(".trade-side--friend") { assert_selector ".trade-card__remove[aria-label='Remove Blue Depths']" }
    click_on "Send the proposal"
    assert_selector ".toast", text: /Lea has 7 days to answer/
    assert_selector ".trade-board .trade-chip--accent", text: /WAITING/i
    assert_empty draft_entries
    trade = Game::Trade.sole
    assert_equal [ [ "offer", @portal, 2 ], [ "request", @depths, 1 ] ], trade.items.order(:side).map { [ it.side, it.card_season_id, it.quantity ] }

    find(".toast .toast__close").click
    page.go_back
    assert_current_path home_path(locale: :en)
    sign_out
    assert_signed_out
    sign_in @lea
    visit trade_path(token: trade.token, locale: :en)
    assert_no_selector "#trade-picker", visible: :all
    within(".trade-board") { click_on "Counter" }
    assert_selector ".trade-side--editing", count: 2
    assert_selector ".trade-board .trade-chip--accent", text: /EDITING/i
    assert_current_path counter_trade_path(token: trade.token, locale: :en)
    assert_selector ".trade-side--own .trade-add:focus"
    page.execute_script("window.stayedOnPage = true")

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
    assert page.evaluate_script("window.stayedOnPage === true"), "the counter-proposal closed and reopened in place"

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

  test "abandoning a draft forgets it" do
    sign_in @hugo
    visit new_trade_path(locale: :en, friend: @max.token)
    find(".trade-side--own .trade-add").click
    pick_toggle("Portal").click
    place_picks
    assert_equal 1, draft_entries.size

    click_on "Abandon"

    assert_current_path trades_path(locale: :en)
    assert_empty draft_entries
    visit new_trade_path(locale: :en, friend: @max.token)
    assert_selector ".trade-side--own .trade-add"
    assert_no_selector ".trade-card__remove"
  end
end
