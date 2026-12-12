require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"

# A deferred duel on the Duels screen: listed under YOUR MOVE for who must answer or place, and under WAITING after.
class DeferredDuelsScreenTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LanesDuels

  setup { befriended_with_decks }

  test "the challenged friend finds the challenge in YOUR MOVE and accepts it from the duel page" do
    duel = challenge_of(:lanes, deferred: true)
    sign_in(@hugo)

    get duels_path(locale: :en)
    assert_select "#duel-to-play-heading", "YOUR MOVE · 1"
    assert_select "a[href=?]", duel_path(locale: :en, token: duel.token)

    get duel_path(locale: :en, token: duel.token)
    assert_select "form[action=?]", accept_duel_challenge_path(locale: :en, token: duel.token)
    post accept_duel_challenge_path(locale: :en, token: duel.token), params: { move_number: duel.move_number }
    assert_equal "active", duel.reload.state
  end

  test "the challenger finds a running deferred duel under WAITING once their cards are placed" do
    duel = duel_of(:lanes, deferred: true)
    sign_in(@lea)

    get duels_path(locale: :en)
    assert_select "#duel-to-play-heading", "YOUR MOVE · 1"
    assert_select "#tab-duels-badge .tab-bar__badge", "1"
    cards = [ { card: next_hand_card(duel.token), lane: 1 } ]
    Game::PlaceCards.new.call(player: @lea, token: duel.token, turn: duel.awaited_turn, cards:).value!

    get duels_path(locale: :en)
    assert_select "#duel-waiting-heading", "WAITING · 1"
    assert_select "#duel-to-play-heading", false
    assert_select "#tab-duels-badge *", false

    Game::PlaceCards.new.call(player: @hugo, token: duel.token, turn: 1, cards: [ { card: next_hand_card(duel.token, :opponent), lane: 1 } ]).value!
    get duels_path(locale: :en)
    assert_select "#duel-to-play-heading", "YOUR MOVE · 1"
    assert_select "#tab-duels-badge .tab-bar__badge", "1"
  end
end
