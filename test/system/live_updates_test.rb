require "application_system_test_case"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"

class LiveUpdatesTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include GamePacks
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
  end

  def befriend(first, second)
    low, high = [ first.id, second.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
  end

  def sign_in(player)
    sign_in_browser(player.steam_id)
    visit home_path(locale: :en)
  end

  def listening
    assert_selector "turbo-cable-stream-source[connected]", visible: :all
    page.execute_script("window.liveMark = true")
  end

  def not_reloaded? = page.evaluate_script("window.liveMark === true")

  def listening_to_all
    assert_selector "turbo-cable-stream-source[connected]", visible: :all
    assert_no_selector "turbo-cable-stream-source:not([connected])", visible: :all
    page.execute_script("window.liveMark = true")
  end

  def open_epic(player)
    create_pack(player, cards: [ @portal ] * 5)
    Game::OpenPack.new.call(player:).value!
  end

  def goal_figures
    goal = Game::CurrentGoal.call
    [ goal[:total], goal[:target] ].map { ActiveSupport::NumberHelper.number_to_delimited(it) }.join(" / ")
  end

  def deliver = perform_enqueued_jobs(only: PlayerStreamJob)

  test "a proposal and a counter reach the other player without a reload and move the badge" do
    befriend(@hugo, @lea)
    Game::Holding.create!(player_id: @hugo.id, card_season_id: @portal, quantity: 4, reserved: 0)
    Game::Holding.create!(player_id: @lea.id, card_season_id: @depths, quantity: 2, reserved: 0)

    sign_in @hugo
    assert_selector ".hub-menu a.menu-item #menu-trades-badge", visible: :all
    assert_no_selector "#menu-trades-badge .menu-item__badge", visible: :all
    listening
    using_session("lea") do
      sign_in @lea
      visit trades_path(locale: :en)
      assert_selector ".trades"
      listening
    end

    trade = Game::ProposeTrade.new.call(player: @lea, recipient: @hugo, offer: { @depths => 1 }, request: { @portal => 2 }).value!
    deliver

    assert_selector ".hub-menu a.menu-item .menu-item__badge--alert", text: "1"
    assert_selector ".hub-menu a.menu-item .visually-hidden", text: ", 1 trade to see", visible: :all
    assert not_reloaded?
    using_session("lea") do
      assert_selector ".trade-row", text: /HUGO/i
      assert_selector ".trade-board .trade-chip", text: /WAITING/i
      assert not_reloaded?
    end

    Game::CounterTrade.new.call(player: @hugo, trade_id: trade.id, revision: Game::Trade.find(trade.id).revision, offer: { @portal => 1 }, request: { @depths => 1 }).value!
    deliver

    assert_no_selector "#menu-trades-badge .menu-item__badge", visible: :all
    assert not_reloaded?
    using_session("lea") do
      assert_selector ".trade-board .trade-chip", text: /YOUR TURN/i
      within(".trade-board") { assert_button "Accept" }
      assert not_reloaded?
    end
  end

  test "an invitation reaches the Friends screen, and its acceptance tells the sender NOUVEL AMI" do
    sign_in @hugo
    visit friends_path(locale: :en)
    listening

    Game::SendInvitation.new.call(player: @max, code: "7K2Q-F3NX").value!
    deliver
    assert_selector ".friends__invitation", text: "Max invites you"
    assert not_reloaded?

    Game::SendInvitation.new.call(player: @hugo, code: "8F2D-K9XM").value!
    invitation = Game::Invitation.pending.find_by!(sender_id: @hugo.id)
    Game::AcceptInvitation.new.call(player: @lea, token: invitation.token).value!
    deliver

    assert_selector ".toast", text: "Lea is now one of your friends."
    assert_selector ".friends__friend", text: "Lea"
    assert not_reloaded?
  end

  test "the Friends screen holds its refresh while a code is typed" do
    sign_in @hugo
    visit friends_path(locale: :en)
    listening
    page.execute_script("addEventListener('gameble:friends-updated', () => { document.body.dataset.signal = 'seen' })")
    fill_in "Friend code", with: "8F2D"

    Game::SendInvitation.new.call(player: @max, code: "7K2Q-F3NX").value!
    deliver
    assert_selector "body[data-signal=seen]"
    assert_no_selector ".friends__invitation", text: "Max invites you"
    assert_field "Friend code", with: "8F2D-"

    fill_in "Friend code", with: ""
    assert_selector ".friends__invitation", text: "Max invites you"
  end

  test "a partner's update during an in-place counter-proposal keeps the picks, and the board catches up once it ends" do
    [ @lea, @max ].each { befriend(@hugo, it) }
    Game::Holding.create!(player_id: @hugo.id, card_season_id: @portal, quantity: 4, reserved: 0)
    Game::Holding.create!(player_id: @lea.id, card_season_id: @depths, quantity: 2, reserved: 0)
    Game::Holding.create!(player_id: @max.id, card_season_id: @depths, quantity: 1, reserved: 0)
    trade = Game::ProposeTrade.new.call(player: @lea, recipient: @hugo, offer: { @depths => 1 }, request: { @portal => 2 }).value!
    deliver

    sign_in @hugo
    visit trade_path(token: trade.token, locale: :en)
    listening
    page.execute_script("addEventListener('gameble:trades-updated', () => { document.body.dataset.signals = (Number(document.body.dataset.signals || 0) + 1).toString() })")
    within(".trade-board") { click_on "Counter" }
    within(".trade-side--own") do
      find(".stepper__button--more").click
      assert_selector ".stepper[aria-valuenow='3']"
    end

    Game::ProposeTrade.new.call(player: @max, recipient: @hugo, offer: { @depths => 1 }, request: { @portal => 1 }).value!
    deliver
    assert_selector "body[data-signals='1']"
    Game::CancelTrade.new.call(player: @lea, trade_id: trade.id).value!
    deliver
    assert_selector "body[data-signals='2']"

    assert_selector ".trade-side--editing", count: 2
    within(".trade-side--own") { assert_selector ".stepper[aria-valuenow='3']" }
    assert_no_selector ".trade-row", text: /MAX/i
    assert not_reloaded?

    click_on "Discard the changes"
    within("#trade-undo-dialog") { click_on "Discard the changes" }

    assert_selector ".trade-board .trade-chip--muted", text: /CLOSED/i
    assert_selector ".trade-row", text: /MAX/i
    assert_no_selector ".trade-side--editing"
    assert not_reloaded?
  end

  test "a board caught up after a counter-proposal ends picks from the collection the update brought, its typed filter kept" do
    [ @lea, @max ].each { befriend(@hugo, it) }
    soldier = catalog_card_seasons(:common_card_one).id
    crown = catalog_card_seasons(:legendary_card_one).id
    Game::Holding.create!(player_id: @hugo.id, card_season_id: @portal, quantity: 2, reserved: 0)
    Game::Holding.create!(player_id: @hugo.id, card_season_id: soldier, quantity: 1, reserved: 0)
    Game::Holding.create!(player_id: @hugo.id, card_season_id: catalog_card_seasons(:uncommon_card_one).id, quantity: 1, reserved: 0)
    Game::Holding.create!(player_id: @lea.id, card_season_id: @depths, quantity: 1, reserved: 0)
    Game::Holding.create!(player_id: @max.id, card_season_id: crown, quantity: 1, reserved: 0)
    to_max = Game::ProposeTrade.new.call(player: @hugo, recipient: @max, offer: { soldier => 1 }, request: { crown => 1 }).value!
    trade = Game::ProposeTrade.new.call(player: @lea, recipient: @hugo, offer: { @depths => 1 }, request: { @portal => 1 }).value!
    deliver

    sign_in @hugo
    visit trade_path(token: trade.token, locale: :en)
    listening
    page.execute_script("addEventListener('gameble:trades-updated', () => { document.body.dataset.signal = 'seen' })")
    within(".trade-board") { click_on "Counter" }
    find(".trade-side--own .trade-add").click
    within(".trade-picker") do
      assert_selector ".trade-pick__toggle[aria-label^='Tin Soldier,']"
      assert_no_selector ".trade-pick__toggle[aria-label^='Golden Crown,']"
      find(".trade-pick__toggle[aria-label^='Green Hills,']").click
      click_on "Place", exact: true
    end
    assert_selector ".trade-side--own.trade-side--editing .trade-card__remove[aria-label='Remove Green Hills']"
    find(".trade-side--own .trade-add").click
    within(".trade-picker") do
      find("input[type=search]").set("Golden")
      assert_selector ".trade-picker__empty[data-reason=unmatched]"
      click_on "Cancel"
    end
    assert_no_selector ".trade-picker", visible: true

    Game::AcceptTrade.new.call(player: @max, trade_id: to_max.id, revision: Game::Trade.find(to_max.id).revision).value!
    deliver
    assert_selector "body[data-signal=seen]"
    assert_selector ".trade-side--own.trade-side--editing .trade-card__remove[aria-label='Remove Green Hills']"
    assert_no_selector ".trade-row .trade-chip--lime"

    click_on "Discard the changes"
    within("#trade-undo-dialog") { click_on "Discard the changes" }
    assert_selector ".trade-row .trade-chip--lime", text: /DONE/i
    assert_no_selector ".trade-side--editing"
    assert not_reloaded?

    within(".trade-board") { click_on "Counter" }
    assert_selector ".trade-side--own.trade-side--editing .trade-card__remove[aria-label='Remove Portal']"
    assert_no_selector ".trade-side--own.trade-side--editing .trade-card__remove[aria-label='Remove Green Hills']"
    find(".trade-side--own .trade-add").click
    within(".trade-picker") do
      assert_field "trade-picker-search", with: "Golden"
      assert_selector ".trade-pick", count: 1
      assert_selector ".trade-pick__toggle[aria-label^='Golden Crown,']"
      click_on "Clear filters"
      assert_selector ".trade-pick", count: 3
      assert_selector ".trade-pick__toggle[aria-label^='Green Hills,']"
      assert_no_selector ".trade-pick__toggle[aria-label^='Tin Soldier,']"
    end
  end

  test "a public player's opening moves the other browsers' gauge at the next tick and tops their feed, without a reload" do
    Game::SumWeeklyGoalJob.new.perform
    sign_in @max
    assert_selector "#community-goal .hub-goal__figures", text: goal_figures
    listening_to_all
    using_session("feed") do
      visit feed_path(locale: :en)
      assert_selector ".feed__empty", text: "Nothing here yet."
      listening_to_all
    end

    open_epic(@hugo)
    perform_enqueued_jobs(only: LiveFeedJob)
    Game::SumWeeklyGoalJob.new.perform
    LiveGoalJob.perform_now

    assert_equal 1, Game::CurrentGoal.call[:total]
    assert_selector "#community-goal .hub-goal__figures", text: goal_figures
    assert_selector "#live-ticker [data-ticker-target=run] > .ticker__item", text: "Hugo pulled Portal", count: 5, visible: :all
    assert not_reloaded?
    using_session("feed") do
      assert_selector "#feed-entries > li.feed__entry", count: 6
      assert_selector "#feed-entries > li:first-child .feed__headline-kicker", text: /completes the set/i
      assert_selector "#feed-entries > li:first-child .feed__headline-title", text: "Valve"
      assert_no_selector ".feed__empty"
      assert not_reloaded?
    end
  end

  test "the live feed keeps the older pages already loaded when a new entry tops it" do
    (Game::FeedEntries::LIMIT / 5 + 1).times { open_epic(@hugo) }
    perform_enqueued_jobs(only: LiveFeedJob)
    visit feed_path(locale: :en)
    assert_selector "#feed-entries > li.feed__entry", count: Game::FeedEntries::LIMIT
    page.execute_script("document.querySelector('.feed__pages').scrollIntoView()")
    total = Game::FeedEntry.where(notable: true).count
    assert_selector "#feed-entries > li.feed__entry", count: total
    listening_to_all

    create_pack(@hugo, cards: [ catalog_card_seasons(:legendary_card_one).id ] * 5)
    Game::OpenPack.new.call(player: @hugo).value!
    perform_enqueued_jobs(only: LiveFeedJob)

    assert_selector "#feed-entries > li.feed__entry:nth-child(-n+5) .feed__tag--legendary", count: 5
    assert_selector "#feed-entries > li.feed__entry", count: total + 5
    assert not_reloaded?
  end
end
