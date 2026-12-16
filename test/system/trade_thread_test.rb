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

  def geometry(selector)
    evaluate_script("(() => { const r = document.querySelector(#{selector.to_json}).getBoundingClientRect(); return { left: r.left, right: r.right, width: r.width, height: r.height } })()")
  end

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

  test "from 900px the thread is a 320px column beside the board and the list is one LISTE away" do
    open_thread @hugo
    assert_selector "#trade-thread"

    board = geometry("#trade-board")
    thread = geometry("#trade-thread")
    assert_operator thread["left"], :>=, board["right"]
    assert_in_delta 320, thread["width"], 1
    assert_operator thread["height"], :>=, board["height"] - 2
    assert_no_selector "nav.trades__list"
    assert_no_selector ".trade-fold"

    click_link "List"

    assert_current_path trades_path(locale: :en)
    assert_selector "nav.trades__list a.trade-row"
  end

  test "under 900px the thread is a panel under the board with the list below it" do
    resize_to(800, 900)
    open_thread @hugo

    assert_operator geometry("#trade-thread")["left"].to_f, :>=, 0
    assert_selector "#trade-thread"
    assert_no_selector ".trade-fold"
    assert_selector "nav.trades__list a.trade-row"
  end

  test "on the phone a fold opens the thread in a sheet, counts what arrived meanwhile and announces inside the sheet" do
    resize_to(390, 844)
    open_thread @hugo
    assert_selector "turbo-cable-stream-source[connected]", visible: :all
    assert_no_selector "#trade-thread"
    assert_selector "button.trade-fold", text: /MESSAGES \(0\)/i

    lea_writes "Is it still free?"
    deliver

    assert_selector "button.trade-fold", text: /MESSAGES \(1\) · 1 NEW/i
    assert_selector "button.trade-fold[aria-label='Messages, 1, 1 new']"
    assert_selector "#thread-fold-status-#{@trade.token} p", text: "New message from Lea", visible: :all

    find("button.trade-fold").click

    assert_selector "dialog#trade-thread-sheet[open] #trade-thread"
    assert_selector "dialog#trade-thread-sheet .trade-thread__message", text: "Is it still free?"
    assert_equal "thread-messages-#{@trade.token}", evaluate_script("document.activeElement.id")
    assert_selector ".trade-fold__unread[hidden]", visible: :all

    lea_writes "Take your time"
    deliver
    within("dialog#trade-thread-sheet") do
      assert_selector "#thread-announcements-#{@trade.token} p", text: "Lea: Take your time", visible: :all
      fill_in "Your message", with: "Thanks"
      click_button "Send"
      assert_selector ".trade-thread__message", text: "Thanks"
      assert_selector "#thread-announcements-#{@trade.token} p", text: "Message sent.", visible: :all
    end

    find("dialog#trade-thread-sheet .modal__close").click
    assert_no_selector "dialog#trade-thread-sheet[open]"
    assert_no_selector "#trade-thread"
    assert_selector "button.trade-fold", text: /MESSAGES \(3\)/i
  end

  test "the thread and its sheet fit 320px wide at 200 percent text" do
    resize_to(320, 700)
    open_thread @hugo
    lea_writes "A long message from Lea that wraps over several lines at this width and at double the text size"
    deliver
    execute_script("document.documentElement.style.fontSize = '200%'")

    assert_selector "button.trade-fold"
    assert_not overflows_sideways?
    find("button.trade-fold").click
    assert_selector "dialog#trade-thread-sheet[open] #trade-thread"
    assert_not overflows_sideways?
    assert_operator geometry("dialog#trade-thread-sheet .bottom-sheet__panel")["right"], :<=, 320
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
