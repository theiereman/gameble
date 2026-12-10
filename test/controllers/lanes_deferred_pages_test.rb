require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"

class LanesDeferredPagesTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LanesDuels

  setup do
    freeze_time
    befriended_with_decks
    @hugo.update!(persona_name: "Hugo")
    @duel = duel_of(:lanes, deferred: true)
  end

  def open_board(player, locale: :en)
    sign_in(player)
    get duel_path(token: @duel.token, locale:)
    assert_response :success
  end

  def place(player)
    duel = @duel.reload
    role = player == @lea ? :challenger : :opponent
    cards = [ { card: next_hand_card(duel.token, role), lane: duel.awaited_turn } ]
    Game::PlaceCards.new.call(player:, token: duel.token, turn: duel.awaited_turn, cards:).value!
  end

  def play_turn
    place(@lea)
    place(@hugo)
  end

  def replayed_turns = css_select("template[data-duel-lanes-target=replay]").map { it["data-turn"].to_i }

  test "before placing, the strip tells the deadline and the time left, with a back to Duels and no clock" do
    travel 1.hour

    open_board(@lea)

    assert_select ".lanes-deferred__strip", text: /DEFERRED\s+Play before/
    assert_select ".lanes-deferred__left", "1 d 23 h left"
    assert_select ".lanes-board__header a.lanes-board__back[href=?]", duels_path(locale: :en)
    assert_select ".lanes-clock", 0
    assert_select ".lanes-deferred__placed", 0
  end

  test "under a day the strip counts hours alone" do
    travel 40.hours

    open_board(@lea)

    assert_select ".lanes-deferred__left", "8 h left"
  end

  test "the first to place reads that the cards are placed and may leave" do
    place(@lea)

    open_board(@lea, locale: :fr)

    assert_select ".lanes-deferred__strip", text: /DIFFÉRÉ\s+Hugo joue… jusqu'à/
    assert_select ".lanes-deferred__placed", text: /Cartes posées\./
    assert_select ".lanes-deferred__placed a[href=?]", duels_path(locale: :fr), text: "RETOUR AUX DUELS"
  end

  test "only the last unwatched turn is played out, and not again once seen" do
    2.times { play_turn }

    open_board(@lea)
    assert_equal [ 2 ], replayed_turns
    assert_select ".lanes-journal__row", minimum: 2

    post duel_seen_path(token: @duel.token, locale: :en), params: { turn: 2 }
    open_board(@lea)
    assert_empty replayed_turns
  end

  test "the warning of an empty turn stays after the turns that follow" do
    place(@hugo)
    travel_to @duel.reload.move_deadline_at + 1.minute
    sweep_duel_deadlines
    play_turn

    open_board(@lea)

    assert_select ".lanes-score__warning", "Empty turn: one more and you lose the duel."
    open_board(@hugo)
    assert_select ".lanes-score__warning", 0
  end

  test "the result reads the days a turn and the days it lasted, and the rematch keeps the pace" do
    travel 3.days + 1.hour
    end_duel(@duel)

    open_board(@lea)

    assert_select ".lanes-result__note", "Deferred duel · 2 days per turn · 4 days"
    assert_select ".lanes-result__rematch a[href=?]", duels_path(locale: :en, friend: @hugo.token, days: 2)
  end
end
