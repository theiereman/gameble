require "application_system_test_case"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/holdings"
require_relative "../../app/domains/game/test/support/game_trades"
require_relative "../../app/domains/game/test/support/weekly_goals"
require_relative "../../app/domains/game/test/support/feed_entries"
require_relative "../../app/domains/game/test/support/mission_records"

class LiveUpdatesTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include GamePacks
  include SteamSignIn
  include Friendships
  include Holdings
  include GameTrades
  include WeeklyGoals
  include FeedEntries
  include MissionRecords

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
    make_friends(first, second)
  end

  def sign_in(player)
    sign_in_browser(player.steam_id)
    visit home_path(locale: :en)
  end

  def not_reloaded? = page.evaluate_script("window.liveMark === true")

  def listening
    assert_selector "turbo-cable-stream-source[connected]", visible: :all
    page.execute_script("window.liveMark = true")
  end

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
    hold(@hugo, @portal, 4)
    hold(@lea, @depths, 2)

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
      assert_selector "nav.trades-rail a.trades-rail__trade[aria-label^='Hugo,']"
      assert_selector ".trade-board .trade-chip", text: /WAITING/i
      assert not_reloaded?
    end

    Game::CounterTrade.new.call(player: @hugo, trade_id: trade.id, revision: trade_revision(trade.id), offer: { @portal => 1 }, request: { @depths => 1 }).value!
    deliver

    assert_no_selector "#menu-trades-badge .menu-item__badge", visible: :all
    assert not_reloaded?
    using_session("lea") do
      assert_selector ".trade-board .trade-chip", text: /YOUR TURN/i
      within(".trade-board") { assert_button "Accept" }
      assert not_reloaded?
    end
  end

  def propose_a_trade_on_its_mission_day
    travel_to(mission_day("trade", from: Time.current.utc.to_date).in_time_zone("UTC") + 9.hours)
    befriend(@hugo, @lea)
    hold(@hugo, @portal, 2)
    hold(@lea, @depths, 2)
    Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { @portal => 1 }, request: { @depths => 1 }).value!
  end

  def accept_as_lea(trade)
    Game::AcceptTrade.new.call(player: @lea, trade_id: trade.id, revision: trade_revision(trade.id)).value!
    record_missions
    deliver
  end

  test "a trade accepted while its proposer is on the collection tells them once that their mission is finished, without a reload" do
    trade = propose_a_trade_on_its_mission_day
    sign_in @hugo
    visit library_path(locale: :en)
    listening

    accept_as_lea(trade)

    assert_selector ".toast", text: /Mission accomplished\s+Make a trade/i, count: 1
    assert not_reloaded?
  end

  test "a mission finished while the hub is open turns its line to Collect without a reload" do
    trade = propose_a_trade_on_its_mission_day
    sign_in @hugo
    assert_selector "#missions [data-mission-line=trade] .missions__figure", text: "0 / 1"
    listening

    accept_as_lea(trade)

    assert_selector "#missions [data-mission-line=trade] .button", text: /collect/i
    assert not_reloaded?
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
    invitation = pending_invitation_from(@hugo)
    Game::AcceptInvitation.new.call(player: @lea, token: invitation.token).value!
    deliver

    assert_selector ".toast", text: "Lea is now one of your friends."
    assert_selector ".friends__friend", text: "Lea"
    assert not_reloaded?
  end

  test "a public player's opening moves the other browsers' gauge at the next tick and tops their feed, without a reload" do
    sum_weekly_goal!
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
    sum_weekly_goal!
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
    total = notable_feed_entry_count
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
