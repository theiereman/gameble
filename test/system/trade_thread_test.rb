require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/game_trades"

class TradeThreadTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include SteamSignIn
  include Friendships
  include GameTrades

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @max = accounts_players(:administrator)
    @hugo.update!(persona_name: "Hugo")
    @lea.update!(persona_name: "Lea")
    @max.update!(persona_name: "Max")
    make_friends(@hugo, @lea)
    make_friends(@hugo, @max)
    @trade = create_trade_row!(@hugo, @lea, status: "open", proposed_at: Time.current, expires_at: 7.days.from_now)
  end

  def open_thread(player)
    sign_in_browser(player.steam_id)
    visit trade_path(token: @trade.token, locale: :en)
  end

  def deliver = perform_enqueued_jobs(only: PlayerStreamJob)

  def lea_writes(body) = Game::Conversations::PostMessage.new.call(player: @lea, trade_token: @trade.token, body:).value!

  def overflows_sideways? = evaluate_script("document.documentElement.scrollWidth > document.documentElement.clientWidth")

  test "a message sent in one session appears live in the other and a third player has no thread" do
    open_thread @hugo
    assert_selector "turbo-cable-stream-source[connected]", visible: :all
    using_session("lea") do
      open_thread @lea
      assert_selector "turbo-cable-stream-source[connected]", visible: :all
      assert_selector "#trade-thread", text: /No message yet/
    end

    fill_in "Your message", with: "Is it still free?"
    click_button "Send"
    assert_selector ".trade-thread__message", text: "Is it still free?"
    assert_field "Your message", with: ""
    deliver

    using_session("lea") do
      assert_selector ".trade-thread__message .trade-thread__author", text: "Hugo"
      assert_selector ".trade-thread__message", text: "Is it still free?"
      assert_selector "#thread-announcements-#{@trade.token} p", text: "Hugo: Is it still free?", visible: :all
      assert_no_selector "#thread-empty-#{@trade.token}"
      fill_in "Your message", with: "Yes, take it"
      click_button "Send"
      assert_selector ".trade-thread__message", text: "Yes, take it"
    end
    deliver
    assert_selector ".trade-thread__message", text: "Yes, take it"
    assert_selector ".trade-thread__message", count: 2

    using_session("max") do
      open_thread @max
      assert_no_selector "#trade-thread"
    end
  end

  test "when the trade ends the field gives way to the closed line and the messages stay" do
    Game::Conversations::PostMessage.new.call(player: @lea, trade_token: @trade.token, body: "Hello").value!
    open_thread @hugo
    assert_selector "form.trade-thread__form"

    Game::CancelTrade.new.call(player: @hugo, trade_id: @trade.id).value!
    visit trade_path(token: @trade.token, locale: :en)

    assert_no_selector "form.trade-thread__form"
    assert_selector "#trade-thread", text: "Trade over: messages read-only"
    assert_selector ".trade-thread__message", text: "Hello"
  end

  def geometry(selector)
    evaluate_script("(() => { const r = document.querySelector(#{selector.to_json}).getBoundingClientRect(); return { left: r.left, right: r.right, top: r.top, bottom: r.bottom, width: r.width, height: r.height } })()")
  end

  test "beside the rail the thread is a column right of the board and as tall as it: 340px wide on a desktop, 280px on a tablet" do
    sign_in_browser(@hugo.steam_id)
    { [ 1280, 900 ] => 340, [ 800, 900 ] => 280 }.each do |(width, height), column|
      resize_to(width, height)
      visit trade_path(token: @trade.token, locale: :en)
      assert_selector "#trade-thread"
      assert_selector "nav.trades-rail a.trades-rail__trade[aria-current=page]"

      rail = geometry("nav.trades-rail")
      board = geometry("#trade-board")
      thread = geometry("#trade-thread")
      assert_operator board["left"], :>=, rail["right"]
      assert_operator thread["left"], :>=, board["right"]
      assert_in_delta column, thread["width"], 1
      assert_operator thread["height"], :>=, board["height"] - 2
      assert_no_selector ".trades__list"
    end
  end

  test "on a phone the thread is a panel under the board on the same screen, and what arrives shows in it" do
    resize_to(390, 844)
    open_thread @hugo
    assert_selector "turbo-cable-stream-source[connected]", visible: :all
    assert_no_selector "nav.trades-rail"

    board = geometry("#trade-board")
    thread = geometry("#trade-thread")
    assert_operator thread["top"], :>=, board["bottom"]
    assert_in_delta board["left"], thread["left"], 1
    assert_in_delta board["width"], thread["width"], 1

    lea_writes "Is it still free?"
    deliver

    assert_selector "#trade-thread .trade-thread__message", text: "Is it still free?"
    assert_selector "#thread-announcements-#{@trade.token} p", text: "Lea: Is it still free?", visible: :all
    fill_in "Your message", with: "Thanks"
    click_button "Send"
    assert_selector ".trade-thread__message", text: "Thanks"
    assert_selector "#thread-announcements-#{@trade.token} p", text: "Message sent.", visible: :all
    assert_selector "#thread-count-#{@trade.token}", text: "2"
  end

  test "the board and its thread fit 320px wide at 200 percent text" do
    resize_to(320, 700)
    open_thread @hugo
    lea_writes "A long message from Lea that wraps over several lines at this width and at double the text size"
    deliver
    execute_script("document.documentElement.style.fontSize = '200%'")

    assert_selector "#trade-thread .trade-thread__message"
    assert_not overflows_sideways?
    assert_operator geometry("#trade-thread")["right"], :<=, 320
  end

  test "a refused send keeps the text and the field carries the reason" do
    open_thread @hugo
    store = TradeMessagesController.cache_store
    store.define_singleton_method(:increment) { |*| 99 }

    fill_in "Your message", with: "Too fast"
    click_button "Send"

    assert_selector "#thread-error-#{@trade.token}", text: "You are writing too fast. Try again in 30 seconds."
    assert_selector "textarea[aria-invalid=true][aria-describedby='thread-error-#{@trade.token}']"
    assert_field "Your message", with: "Too fast"
    assert_equal "thread-field-#{@trade.token}", evaluate_script("document.activeElement.id")
  ensure
    store.singleton_class.remove_method(:increment) if store&.singleton_class&.method_defined?(:increment, false)
  end

  test "when the trade closes while the player types, the closed line replaces the field and the unsent text stays" do
    open_thread @hugo
    assert_selector "turbo-cable-stream-source[connected]", visible: :all
    fill_in "Your message", with: "Half a sentence"

    Game::CancelTrade.new.call(player: @hugo, trade_id: @trade.id).value!
    deliver

    assert_no_selector "form.trade-thread__form"
    assert_selector "#trade-thread", text: "Trade over: messages read-only"
    assert_field "unsent", with: "Half a sentence", readonly: true
  end
end
