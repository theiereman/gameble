require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"
require_relative "../support/holdings"

class LanesDuelPagesTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LanesDuels
  include Holdings

  setup do
    befriended_with_decks
    @lea.update!(persona_name: "Lea")
    @hugo.update!(persona_name: "Hugo")
  end

  def visit_as(player, path)
    sign_in(player)
    get path
  end

  def accept(duel) = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!

  def trade_challenge
    mine = catalog_card_seasons(:portal_one).id
    theirs = catalog_card_seasons(:rare_card_one).id
    hold(@lea, mine, 3)
    hold(@hugo, theirs, 2)
    go_offline(@lea)
    @trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { theirs => 1 }, request: { mine => 2 }).value!
    Game::ChallengeFromTrade.new.call(player: @lea, trade_id: @trade.id, days: 3).value!
  end

  test "a player with no seat is refused a lanes duel" do
    duel = duel_of(:lanes)

    visit_as(accounts_players(:administrator), duel_path(token: duel.token, locale: :en))

    assert_response :forbidden
    assert_no_draw_order(response.body, duel)
  end

  test "a started or finished lanes duel sends each seat back to the duels screen" do
    duel = duel_of(:lanes)

    [ [], [ :end_duel ] ].each do |steps|
      steps.each { send(it, duel) }
      [ @lea, @hugo ].each do |player|
        visit_as(player, duel_path(token: duel.token, locale: :en))

        assert_redirected_to duels_path(locale: :en)
        assert_no_draw_order(response.body, duel)
      end
    end
  end

  test "a challenged lanes duel opens on its challenge for each seat" do
    duel = challenge_of(:lanes)

    visit_as(@lea, duel_path(token: duel.token, locale: :en))
    assert_response :success
    assert_select "form[action='#{cancel_duel_challenge_path(token: duel.token, locale: :en)}']"
    assert_no_draw_order(response.body, duel)

    visit_as(@hugo, duel_path(token: duel.token, locale: :en))
    assert_response :success
    assert_select ".duel-board__line"
    assert_no_draw_order(response.body, duel)
  end

  test "a deferred lanes challenge reads its days per move and the other deck" do
    duel = challenge_of(:lanes, deferred: true)

    visit_as(@hugo, duel_path(token: duel.token, locale: :en))

    assert_response :success
    assert_select ".duel-sent__hint", I18n.t("duels.challenge.deferred.days", count: 2, locale: :en)
    assert_select ".duel-challenge__card", 8
    assert_no_draw_order(response.body, duel)
  end

  test "the live challenge shows on the duels screen, received and sent" do
    duel = challenge_of(:lanes)

    visit_as(@hugo, duels_path(locale: :en))
    assert_select "#challenge-received .duel-challenge__card", 8
    assert_no_draw_order(response.body, duel)

    visit_as(@lea, duel_challenge_path(token: duel.token, locale: :en))
    assert_response :success
    assert_select "turbo-frame#challenge-sent"
    assert_no_draw_order(response.body, duel)

    accept(duel)
    visit_as(@lea, duel_challenge_path(token: duel.token, locale: :en))
    assert_response :success
    assert_no_draw_order(response.body, duel)
  end

  test "a trade played as a lanes duel renders at each state, with its days and no lives, shot or score" do
    duel = trade_challenge
    days = I18n.t("trades.duel.deferred", count: 3, locale: :en)

    [ @lea, @hugo ].each do |player|
      visit_as(player, trade_path(token: @trade.token, locale: :en))
      assert_response :success
      assert_select ".trade-duel__fact", days
      assert_no_draw_order(response.body, duel)
    end

    accept(duel)
    [ @lea, @hugo ].each do |player|
      visit_as(player, trade_path(token: @trade.token, locale: :en))
      assert_response :success
      assert_select ".trade-duel__fact", days
      assert_select ".trade-duel__lives, .trade-duel__score, .trade-duel__turn, .trade-duel__play", 0
      assert_select ".trade-duel__fact", { text: /Shot/, count: 0 }
      assert_no_draw_order(response.body, duel)

      get trades_path(locale: :en)
      assert_response :success
      friend = player == @lea ? @hugo : @lea
      assert_includes css_select("body").text, I18n.t("trades.duel.running", name: friend.persona_name, locale: :en)
      assert_not_includes css_select("body").text, I18n.t("trades.row.duel_their_turn", name: friend.persona_name, locale: :en)
    end

    Game::LoseByRemoval.new.call(player: @hugo).value!
    visit_as(@lea, trade_path(token: @trade.token, locale: :en))
    assert_response :success
    assert_select ".trade-duel__verdict"
    assert_select ".trade-duel__lives, .trade-duel__score", 0
    assert_no_draw_order(response.body, duel)
  end
end
