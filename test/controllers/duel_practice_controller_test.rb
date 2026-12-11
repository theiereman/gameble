require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"
require_relative "../../app/domains/game/test/support/shooting_duels"

# The practice button, and the result of a finished version-2 practice duel.
class DuelPracticeControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LiveDuels
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    deck_of(@lea, values: Array.new(8) { [ 5, 3 ] })
  end

  def shooting_practice
    duel = as_shooting(start_practice(@lea))
    duel.update!(opponent_cards: duel.snapshot(:opponent).map { it.merge(attack: 1, defence: 1) })
    duel
  end

  test "the Duels screen offers practice with a deck, and the reason without one" do
    sign_in(@lea)
    get duels_path(locale: :en)
    assert_select ".duel-practice a", "Practice against the bot"
    assert_select "form[action='#{duel_practice_path(locale: :en)}']" do
      assert_select "input[type=radio][name=deck_token]"
      assert_select "button", "Start practice"
    end

    Game::DeckCard.of_player(@lea.id).delete_all
    get duels_path(locale: :en)
    assert_select ".duel-practice button[disabled]", "Practice against the bot"
    assert_select "#duel-practice-reason"
  end

  test "starting practice redirects to the new duel" do
    sign_in(@lea)

    post duel_practice_path(locale: :en)

    assert_redirected_to duel_path(token: Game::Duel.practice.sole.token, locale: :en)
  end

  test "the practice duel is played with the deck chosen" do
    sign_in(@lea)
    get duels_path(locale: :en)
    chosen = css_select("form[action='#{duel_practice_path(locale: :en)}'] input[name=deck_token]").last["value"]

    post duel_practice_path(locale: :en), params: { deck_token: chosen }

    assert_equal chosen, Game::Duel.practice.sole.seat_of(@lea).deck_token
  end

  test "without a usable deck the start is refused on the Duels screen" do
    sign_in(accounts_players(:moderator))

    post duel_practice_path(locale: :en)

    assert_redirected_to duels_path(locale: :en)
    assert_equal Game::StartPracticeDuel.failure_message(:deck_incomplete), flash[:alert]
  end

  test "a version-2 duel still under way has no board and goes back to the Duels screen" do
    duel = shooting_practice
    sign_in(@lea)

    get duel_path(token: duel.token, locale: :en)

    assert_redirected_to duels_path(locale: :en)
  end

  test "a finished duel reads its verdict, both lives over one column per shot, its best shot and three tally tiles" do
    duel = play_out(shooting_practice)
    sign_in(@lea)

    get duel_path(token: duel.token, locale: :en)

    assert_select "#duel-result-heading .duel-result__verdict", "VICTORY!"
    assert_select "#duel-result .duel-thread__shot", duel.shots.where(passed: false).count
    assert_select "#duel-result svg.duel-thread__chart path.duel-thread__line", 2
    assert_select "#duel-result .duel-thread__shot[data-best=true] .duel-thread__best", "Best shot"
    assert_select "#duel-result .duel-tally__tile", 3
    assert_select ".duel-result__tag", "Practice"
    assert_select ".duel-result__versus strong", "Bot"
    assert_select ".duel-thread__shot .duel-thread__foe", duel.shots.where(passed: false).count
    assert_select ".duel-thread__shot .duel-thread__after", "After the shot"
    assert_select ".duel-thread__shot .duel-thread__lives [data-owner=theirs] .duel-thread__owner", "Bot"
    assert_equal [ "Hits", "Average chance", "HP taken off" ], css_select(".duel-tally__label").map { it.text.strip }
    assert_select ".duel-tally__row[data-owner=mine] .duel-tally__value", text: %r{\A(\d+) / \1\z}
    assert_select "#duel-result a.button--danger[href='#{duels_path(locale: :en)}']", "Leave"
  end
end
