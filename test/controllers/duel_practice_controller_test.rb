require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/shooting_duels"

# The practice button, the board of a shooting duel, its shot and pass forms, and what no page of it may hold.
class DuelPracticeControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include ShootingDuels
  include ActiveJob::TestHelper

  HIDDEN_TITLES = %w[Foe-E Foe-F Foe-G Foe-H].freeze

  setup do
    @lea = accounts_players(:player)
    shooting_deck(@lea)
  end

  def ready_duel
    duel = start_practice(@lea)
    foes = ranked_cards(@lea, 8, titles: %w[Foe-A Foe-B Foe-C Foe-D] + HIDDEN_TITLES)
    duel.update!(opponent_cards: foes.map { { card_season_id: it, attack: 5, defence: 3 } })
    rig(duel, challenger: Array.new(8) { [ 5, 3 ] }, opponent: Array.new(8) { [ 5, 3 ] })
  end

  test "the Duels screen offers practice with a deck, and the reason without one" do
    sign_in(@lea)
    get duels_path(locale: :en)
    assert_select "form[action='#{duel_practice_path(locale: :en)}'] button", "Practice against the bot"

    Game::DeckCard.of_player(@lea.id).delete_all
    get duels_path(locale: :en)
    assert_select ".duel-practice button[disabled]", "Practice against the bot"
    assert_select "#duel-practice-reason"
  end

  test "starting practice opens the board against the bot with the catalog line and no timer" do
    sign_in(@lea)

    post duel_practice_path(locale: :en)

    duel = Game::Duel.practice.sole
    assert_redirected_to duel_path(token: duel.token, locale: :en)
    follow_redirect!
    assert_select "#duel-board .duel-table__name", "Bot"
    assert_select ".duel-table__note", "Deck drawn from the catalog"
    assert_select "[data-controller=duel][data-duel-move-number-value='0']"
    assert_select "turbo-cable-stream-source[channel=DuelSeatChannel]"
    assert_no_match(/\d+ s\b|countdown/, css_select("#duel-board").to_s)
  end

  test "without a usable deck the start is refused on the Duels screen" do
    sign_in(accounts_players(:moderator))

    post duel_practice_path(locale: :en)

    assert_redirected_to duels_path(locale: :en)
    assert_equal Game::StartPracticeDuel.failure_message(:deck_incomplete), flash[:alert]
  end

  test "on its shot the board holds every pair's figures and the aiming forms" do
    sign_in(@lea)
    duel = ready_duel

    get duel_path(token: duel.token, locale: :en)

    assert_select "ul[data-duel-target=options] li", 12
    assert_select "li[data-card='0'][data-target='1'] .duel-figure__chance", "63%"
    assert_select "li[data-card='0'][data-target='1'] .duel-figure__hit", "Hit Bot −2"
    assert_select "li[data-card='0'][data-target='1'] .duel-figure__miss", "Miss You −2"
    assert_select "form[action='#{duel_shots_path(token: duel.token, locale: :en)}'] input[name=shot_token]"
    assert_select "li[data-card='0'][data-target='1'] template[data-preview] .duel-preview__chance", "63%"
    assert_select "li[data-card='0'][data-target='1'] template[data-preview] .duel-preview__outcome[data-owner=theirs] .duel-preview__life", "21 → 19"
    assert_select "li[data-card='0'][data-target='1'] template[data-preview] .duel-preview__outcome[data-owner=mine] .duel-preview__life", "22 → 20"
    assert_select ".duel-preview[data-duel-target=preview][hidden]"
    assert_select ".duel-pass button", "Pass the turn · 0/3"
    assert_select "#duel-card-sheet", 0
  end

  test "the middle of the board says what to do, then warns a player almost dead" do
    sign_in(@lea)
    duel = ready_duel

    get duel_path(token: duel.token, locale: :en)

    assert_select ".duel-context[data-spotlight=rest] .duel-context__turn", "Your shot"
    assert_select ".duel-context__hint", "Drag a card onto a target."

    rig(duel, challenger: Array.new(8) { [ 0, 3 ] }, opponent: Array.new(8) { [ 20, 3 ] })
    shoot(@lea, duel, card: 0, target: 0)
    get duel_path(token: duel.token, locale: :en)

    assert_select ".duel-context[data-spotlight=danger] .duel-context__figure", "5 HP"
    assert_select ".duel-context__last", "You missed: you lose 17 HP."
    assert_select ".duel-context__turn", "Bot is aiming…"
  end

  test "a shot goes to its form and the page shows its outcome in the banner and the journal" do
    sign_in(@lea)
    duel = ready_duel

    post duel_shots_path(token: duel.token, locale: :en), params: { move_number: 0, card: 0, target: 1, shot_token: "tap-1" }
    follow_redirect!

    assert_response :success
    assert_equal 1, duel.reload.shots.count
    assert_select ".duel-journal__entry", 1
    assert_select "#duel-banner", /Bot is aiming…/
    post duel_shots_path(token: duel.token, locale: :en), params: { move_number: 0, card: 0, target: 1, shot_token: "tap-1" }
    assert_equal 1, duel.reload.shots.count
    assert_nil flash[:alert]
  end

  test "a shot sent from the board answers with the new board, marked with the shot so its impact can play" do
    sign_in(@lea)
    duel = ready_duel

    post duel_shots_path(token: duel.token, locale: :en), params: { move_number: 0, card: 0, target: 1, shot_token: "tap-1" }, as: :turbo_stream

    assert_response :success
    assert_equal Mime[:turbo_stream], response.media_type
    assert_select "turbo-stream[action=replace][target=duel-board] template [data-shot][data-by-me=true][data-card='0'][data-target='1']"
  end

  test "a stale shot is refused with a message and the board is shown again" do
    sign_in(@lea)
    duel = ready_duel

    post duel_shots_path(token: duel.token, locale: :en), params: { move_number: 9, card: 0, target: 1 }

    assert_redirected_to duel_path(token: duel.token, locale: :en)
    assert_equal Game::Shoot.failure_message(:not_your_move), flash[:alert]
    assert_empty duel.reload.shots
  end

  test "a pass is written and told in the middle of the board" do
    sign_in(@lea)
    duel = ready_duel

    post duel_passes_path(token: duel.token, locale: :en), params: { move_number: 0 }

    assert_equal [ true, "opponent" ], [ duel.reload.shots.sole.passed, duel.shooter ]
    follow_redirect!
    assert_select ".duel-context__last", "You passed your turn."
  end

  test "a player without a seat is refused every page and form" do
    duel = ready_duel
    sign_in(accounts_players(:moderator))

    get duel_path(token: duel.token, locale: :en)
    assert_response :forbidden
    post duel_shots_path(token: duel.token, locale: :en), params: { move_number: 0, card: 0, target: 1 }
    assert_response :forbidden
    post duel_passes_path(token: duel.token, locale: :en), params: { move_number: 0 }
    assert_response :forbidden
    assert_empty duel.reload.shots
  end

  test "no page, stream message or id of a duel holds the other queue's order or a database id" do
    sign_in(@lea)
    duel = ready_duel
    get duel_path(token: duel.token, locale: :en)
    page = response.body

    HIDDEN_TITLES.each { assert_not_includes page, it }
    %w[Foe-A Foe-B Foe-C Foe-D].each { assert_includes page, it }
    assert_not_includes page, seat_of(duel, :opponent).stream_key
    assert_no_match(/duel-\d|data-(?:duel|seat|card-season)-id/, page)

    seat = seat_of(duel, :challenger)
    I18n.with_locale(:en) do
      message = ApplicationController.render(partial: "duels/board", locals: { board: DuelBoard.new(duel.reload, seat, locale: :en) })
      HIDDEN_TITLES.each { assert_not_includes message, it }
    end
  end

  def play_until_over(duel)
    20.times do
      duel.reload
      break if duel.state == "finished"

      state = duel.engine_state
      if state.shooter == :challenger
        shoot(@lea, duel, card: state.hand(:challenger).first, target: state.front_row(:opponent).first)
      else
        Game::PlayBotShot.new.call(token: duel.token, move_number: duel.move_number)
      end
    end
  end

  test "a finished duel reads its verdict, both lives over one column per shot, its best shot and three tally tiles" do
    duel = start_practice(@lea)
    rig(duel, challenger: Array.new(8) { [ 10, 0 ] }, opponent: Array.new(8) { [ 10, 0 ] })
    play_until_over(duel)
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
