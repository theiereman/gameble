require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/holdings"
require_relative "../../app/domains/game/test/support/friendships"

class PlayerStreamTagTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Holdings
  include Friendships

  setup do
    @player = accounts_players(:player)
  end

  def stream_source = css_select("turbo-cable-stream-source[channel=PlayerStreamChannel]").sole

  def public_stream_names
    css_select("turbo-cable-stream-source:not([channel=PlayerStreamChannel])").map { Turbo::StreamsChannel.verified_stream_name(it["signed-stream-name"]) }
  end

  test "a player's pages subscribe to their own stream in the page's locale" do
    sign_in @player

    { en: home_path(locale: :en), fr: friends_path(locale: :fr) }.each do |locale, path|
      get path

      source = stream_source
      assert_equal "PlayerStreamChannel", source["channel"]
      assert_equal PlayerStream.name(@player, locale), Turbo::StreamsChannel.verified_stream_name(source["signed-stream-name"])
    end
    assert_no_match @player.stream_key, response.body.remove(stream_source["signed-stream-name"]), "the key shows only signed"
  end

  test "a visitor's page subscribes to no player's stream" do
    get library_cards_path(locale: :en)
    assert_select "turbo-cable-stream-source[channel=PlayerStreamChannel]", 0

    get how_it_works_path(locale: :en)
    assert_select "turbo-cable-stream-source", 0
  end

  test "the back-office subscribes to the player's stream on its dashboard alone, where the staff queue lives" do
    sign_in accounts_players(:moderator)

    get back_office_path(locale: :en)
    assert_response :success
    assert_select "turbo-cable-stream-source", 1
    assert_equal PlayerStream.name(accounts_players(:moderator), :en), Turbo::StreamsChannel.verified_stream_name(stream_source["signed-stream-name"])

    get back_office_reports_path(locale: :en)
    assert_response :success
    assert_select "turbo-cable-stream-source", 0
  end

  test "menus 03 and 04 and the Trades tab hold the badge slots the stream fills, empty at zero" do
    sign_in @player

    get home_path(locale: :en)

    assert_select ".hub-menu a.menu-item[href='/en/trades'] #menu-trades-badge.stream-slot", 1
    assert_select ".hub-menu a.menu-item[href='/en/market'] #menu-market-badge.stream-slot", 1
    assert_select ".hub-menu .stream-slot .menu-item__badge, .hub-menu .stream-slot .visually-hidden", 0
    assert_select ".tab-bar a.tab-bar__tab[href='/en/exchanges'] #tab-trades-badge.stream-slot", 1
    assert_select "#tab-trades-badge .tab-bar__badge", 0
  end

  test "menu 04 and the Friends tab hold the invitations badge slots" do
    invite!(accounts_players(:moderator), @player)
    invite!(@player, accounts_players(:administrator))
    sign_in @player

    get home_path(locale: :en)

    assert_select "#player-menu a[href='/en/friends'] #player-menu-invitations-badge.stream-slot .menu-item__badge--friends[aria-hidden=true]", "1"
    assert_select "#player-menu-invitations-badge .visually-hidden", "1 invitation waiting for your answer"
    assert_select ".player-chip__button #player-menu-badge.stream-slot .player-chip__badge[aria-hidden=true]", "1"
  end

  test "a player with no invitation to answer sees no count in the player menu" do
    invite!(@player, accounts_players(:moderator))
    sign_in @player

    get home_path(locale: :en)

    assert_select "#player-menu-invitations-badge.stream-slot", 1
    assert_select "#player-menu-invitations-badge .menu-item__badge, #player-menu-invitations-badge .visually-hidden", 0
    assert_select "#player-menu-badge .player-chip__badge", 0
  end

  test "a visitor's page renders no invitations badge slot" do
    get library_cards_path(locale: :en)

    assert_select "#player-menu-badge, #player-menu-invitations-badge", 0
  end

  test "the trades and Friends screens refresh on their signal, held back by a board in edition" do
    friend = accounts_players(:moderator)
    make_friends(@player, friend)
    hold(friend, catalog_card_seasons(:portal_one).id, 1)
    hold(@player, catalog_card_seasons(:rare_card_one).id, 1)
    trade = Game::ProposeTrade.new.call(player: friend, recipient: @player, offer: { catalog_card_seasons(:portal_one).id => 1 },
      request: { catalog_card_seasons(:rare_card_one).id => 1 }).value!
    sign_in @player

    [ trades_path(locale: :en), trade_path(locale: :en, token: trade.token) ].each do |path|
      get path
      assert_select "section.trades[data-controller~='live-refresh'][data-live-refresh-signal-value='trades-updated']", 1
    end

    get counter_trade_path(locale: :en, token: trade.token)
    assert_response :success
    assert_select "section.trades[data-controller~='live-refresh'] .trade-board[data-trade-board-editing-value='true']", 1
    Game::CancelTrade.new.call(player: friend, trade_id: trade.id).value!
    get new_trade_path(locale: :en, friend: friend.token)
    assert_select "section.trades[data-controller~='live-refresh'] .trade-board[data-trade-board-editing-value='true']", 1

    get friends_path(locale: :en)
    assert_select "section.friends[data-controller='live-refresh'][data-live-refresh-signal-value='friends-updated']", 1
  end
end
