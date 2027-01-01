require "test_helper"
require_relative "../support/steam_sign_in"

class DuelGuidesControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn

  setup do
    @lea = accounts_players(:player)
    sign_in(@lea)
  end

  def started
    post duel_guide_path(locale: :en)
    Game::DuelByToken.call(response.location[/\w+\z/])
  end

  def place(duel, cards)
    Game::PlaceCards.new.call(player: @lea, token: duel.token, turn: duel.reload.awaited_turn, cards:).value!
    Game::PlaceBotCards.new.call(token: duel.token, turn: duel.awaited_turn).value!
  end

  test "a player without a deck starts the guided duel, whose board carries the turn's explanations in order" do
    duel = started
    assert_redirected_to duel_path(token: duel.token, locale: :en)
    follow_redirect!

    assert_select "[style]", 0
    assert_equal %w[read play end], css_select(".arena-guide__step").map { it["data-act"] }
    assert_select ".arena-guide__step[data-card='0'][data-slot='2']", /Play Squad on the open slot/
    assert_html_fixture("guided_board", "#duel-board")
  end

  test "after the scripted turns the board explains the family and hands the duel over" do
    duel = started
    3.times do
      asked = Game::ArenaSeat.call(duel.reload, duel.seat_of(@lea), locale: :en).guide.select { it.act == :play }
      place(duel, asked.map { { card: it.card.index, slot: it.slot } })
    end
    get duel_path(token: duel.token, locale: :en)

    assert_equal %w[family hand], css_select(".arena-guide__step").map { it["data-spot"] }
    assert_select ".arena-guide__step", /finish the duel/
    assert_html_fixture("guided_board_handover", "#duel-board")
  end

  test "a player who left the script plays on without explanations" do
    duel = started
    place(duel, [])
    get duel_path(token: duel.token, locale: :en)

    assert_select "#duel-board"
    assert_select "#arena-guide", 0
  end

  test "the guided duel's result leads to the duels screen and its decks, not to another practice" do
    duel = started
    duel.update_columns(state: "finished", ending: "points", result: "challenger", ended_at: Time.current)
    get duel_path(token: duel.token, locale: :en)

    assert_select ".arena-result__actions a", 1
    assert_select ".arena-result__actions a[href=?]", duels_path(locale: :en), text: "Build my deck"
    assert_select ".arena-result form", 0
  end
end
