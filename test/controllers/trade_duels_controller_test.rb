require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/live_duels"

# A received trade proposal played as a duel from the trade board: proposed, answered, withdrawn, then shown while it runs.
class TradeDuelsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Holdings
  include LiveDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @lea.update!(persona_name: "Lea")
    @hugo.update!(persona_name: "Hugo")
    deck_of(@lea, name: "Lea deck")
    deck_of(@hugo, name: "Hugo deck")
    befriend_online(@lea, @hugo)
    @mine = catalog_card_seasons(:portal_one).id
    @theirs = catalog_card_seasons(:rare_card_one).id
    hold(@lea, @mine, 3)
    hold(@hugo, @theirs, 2)
    @trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { @theirs => 1 }, request: { @mine => 2 }).value!
  end

  def proposed(days: 2) = Game::ChallengeFromTrade.new.call(player: @lea, trade_id: @trade.id, days:).value!

  test "the receiver offers a duel from the trade: a sheet with the friend fixed, a deck and the deferred mode only" do
    sign_in(@lea)

    get trade_path(token: @trade.token, locale: :en)

    assert_select ".trade-board__duel button[aria-haspopup=dialog][data-dialog-opener-dialog-value=trade-duel-sheet]", "Propose a duel"
    assert_select "#trade-duel-sheet .modal__title", "Propose a duel to Hugo"
    assert_select "#trade-duel-sheet form[action='#{duel_trade_path(token: @trade.token, locale: :en)}']" do
      assert_select ".trade-duel-friend__name", "Hugo"
      assert_select "input[name=deck_token][checked]", 1
      assert_select "input[name=mode][value=live][disabled]"
      assert_select "input[name=mode][value=deferred][checked]"
      assert_select "input[name=days][value='1'][checked]"
      assert_select "button[type=submit]", "Propose the duel"
    end
  end

  test "the duel is offered to a tied pair as to any other, the refusal never naming the tie" do
    low, high = [ @lea.id, @hugo.id ].minmax
    Game::Market::TiedAccount.create!(low_account_id: low, high_account_id: high, signal: "one_way_trades", facts: {}, refreshed_at: Time.current)
    sign_in(@lea)

    get trade_path(token: @trade.token, locale: :en)

    assert_select ".trade-board__duel button[data-dialog-opener-dialog-value=trade-duel-sheet]", 1
  end

  test "proposing writes a deferred challenge at the days chosen and the board waits for the answer" do
    sign_in(@lea)

    post duel_trade_path(token: @trade.token, locale: :en), params: { mode: "deferred", days: "3" }

    assert_redirected_to trade_path(token: @trade.token, locale: :en)
    duel = Game::Duel.sole
    assert_equal [ "challenged", "deferred", 3, @trade.id ], [ duel.state, duel.mode, duel.turn_days, duel.trade_id ]
    follow_redirect!
    assert_select ".trade-duel__kicker", "Duel proposed to Hugo"
    assert_select "form[action='#{withdraw_duel_trade_path(token: @trade.token, locale: :en)}'] input[name=move_number][value='0']"
    assert_select "form[action='#{accept_trade_path(token: @trade.token, locale: :en)}']", 0
    assert_select ".trade-duel__fact", "Your deck: Lea deck"
    assert_select ".trade-board__message", "Waiting for Hugo's answer."
    assert_select "#trade-duel-sheet", 0
  end

  test "a proposal without valid days is refused with the reason and writes nothing" do
    sign_in(@lea)

    post duel_trade_path(token: @trade.token, locale: :en), params: { days: "9" }

    assert_redirected_to trade_path(token: @trade.token, locale: :en)
    assert_equal Game::Operation.failure_message(:invalid_days, name: "Hugo"), flash[:alert]
    assert_equal 0, Game::Duel.count
  end

  test "the proposer sees the duel offered with both stakes and accepts it: the duel starts and the trade is locked" do
    duel = proposed
    sign_in(@hugo)

    get trade_path(token: @trade.token, locale: :en)
    assert_select ".trade-duel__kicker", "Duel proposed by Lea"
    assert_select ".trade-side__label", /Lea's stake/
    assert_select ".trade-side__label", /Your stake/
    assert_select "form[action='#{accept_duel_trade_path(token: @trade.token, locale: :en)}'] input[name=move_number][value='0']"
    assert_select "form[action='#{refuse_duel_trade_path(token: @trade.token, locale: :en)}'] button.button--danger", "Refuse the duel"
    assert_select "#trade-duel-deck-sheet input[name=deck_token]", 1

    post accept_duel_trade_path(token: @trade.token, locale: :en), params: { move_number: 0 }

    assert_redirected_to trade_path(token: @trade.token, locale: :en)
    assert_equal [ "active", "duelled" ], [ duel.reload.state, @trade.reload.status ]
    follow_redirect!
    assert_select ".trade-duel__kicker", "Duel in progress against Lea"
    assert_select ".trade-card__stake", minimum: 2
    assert_select ".trade-duel__fact b", /\A(24|48) h\z/
    assert_select ".trade-duel__score .trade-duel__life", 2
    assert_select "a.button--link[href='#{duel_path(token: duel.token, locale: :en)}']", "See the duel board"
    assert_select "form[action='#{cancel_trade_path(token: @trade.token, locale: :en)}']", 0
  end

  test "refusing hands the trade back, and withdrawing a proposal leaves it to the receiver" do
    duel = proposed
    sign_in(@hugo)
    post refuse_duel_trade_path(token: @trade.token, locale: :en), params: { move_number: 0 }
    assert_equal [ "cancelled", "open" ], [ duel.reload.state, @trade.reload.status ]
    follow_redirect!
    assert_select ".trade-duel__kicker", 0

    withdrawn = proposed
    sign_in(@lea)
    post withdraw_duel_trade_path(token: @trade.token, locale: :en), params: { move_number: 0 }
    assert_equal [ "cancelled", "open" ], [ withdrawn.reload.state, @trade.reload.status ]
    follow_redirect!
    assert_select "form[action='#{accept_trade_path(token: @trade.token, locale: :en)}']"
  end

  test "an answer from the wrong side is refused with the reason, and a trade with no duel has none to answer" do
    sign_in(@lea)
    post accept_duel_trade_path(token: @trade.token, locale: :en), params: { move_number: 0 }
    assert_response :not_found

    proposed
    post accept_duel_trade_path(token: @trade.token, locale: :en), params: { move_number: 0 }
    assert_equal Game::Operation.failure_message(:not_your_move, name: "Hugo"), flash[:alert]
    assert_equal "challenged", Game::Duel.sole.state

    sign_in(accounts_players(:administrator))
    post refuse_duel_trade_path(token: @trade.token, locale: :en), params: { move_number: 0 }
    assert_response :not_found
  end

  test "a duel won settles the trade: the winner reads it on the board with the way back to the duel" do
    duel = proposed
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: 0).value!
    Game::LoseByRemoval.new.call(player: @hugo)
    sign_in(@lea)

    get trade_path(token: @trade.token, locale: :en)

    assert_select ".trade-chip", "Won"
    assert_select ".trade-duel__turn", /\AVictory\s+against Hugo/
    assert_select "a.button--link[href='#{duel_path(token: duel.token, locale: :en)}']", "Watch the duel again"
    assert_select ".trade-side--friend .trade-card__new", "New"
    assert_select ".trade-side--own .trade-card__new", 0
  end

  test "a finished version-2 trade duel reads its verdict and settlement, with no tally" do
    duel = proposed
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: 0).value!
    Game::LoseByRemoval.new.call(player: @hugo)
    duel.update_columns(rules_version: 2, turn_days: nil, first_caller: "challenger")
    sign_in(@lea)

    get trade_path(token: @trade.token, locale: :en)

    assert_select ".trade-duel__turn", /\AVictory\s+against Hugo/
    assert_select ".trade-duel__text", /You win the bet/
    assert_select ".trade-duel__score, .trade-duel__lives", false
  end
end
