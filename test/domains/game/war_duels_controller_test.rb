require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../../app/domains/game/test/support/lanes_duels"
require_relative "../../../app/domains/game/test/support/squad_wars"

class WarDuelsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LanesDuels
  include SquadWars

  setup do
    befriended_with_decks
    duel = rigged_lanes_duel(challenger: [ 10, 1 ], opponent: [ 1, 3 ])
    play_lanes_turn(duel, challenger: [ [ 0, 1 ] ])
    @duel = end_duel(duel)
    build_war
    move_into_war(@duel, challenger: @theirs.first, opponent: @ours.first)
  end

  test "a squadmate follows a war duel turn by turn, their squad's player named first" do
    sign_in(@ours.last)

    get war_duel_path(locale: :en, token: @duel.token)

    assert_response :success
    assert_select ".war-duel-score[data-outcome=loss] .war-duel-score__player", 2
    assert_select ".war-duel-score__player:first-child", text: /#{@ours.first.persona_name}/
    assert_select ".lanes-result__turn", 1
    assert_select ".lanes-result__turn .lanes-result__who", text: @ours.first.persona_name
    assert_select ".lanes-result__turn .lanes-result__who", text: "You", count: 0
    assert_no_draw_order(response.body, @duel)
  end

  test "a war duel is closed to a player outside the war" do
    sign_in(accounts_players(:administrator))

    get war_duel_path(locale: :en, token: @duel.token)

    assert_redirected_to war_path(locale: :en)
  end

  test "a season duel is listed in the war without a turn by turn reading" do
    play_under_season_rules(@duel)
    sign_in(@ours.last)

    get war_path(locale: :en)
    assert_select "div.duel-history__row", 1
    assert_select "a.duel-history__row", 0

    get war_duel_path(locale: :en, token: @duel.token)
    assert_redirected_to war_path(locale: :en)
  end
end
