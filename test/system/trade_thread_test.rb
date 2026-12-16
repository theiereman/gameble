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
end
