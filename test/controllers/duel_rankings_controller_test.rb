require "test_helper"
require_relative "../support/steam_sign_in"

class DuelRankingsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @lea.update!(persona_name: "Lea")
    @hugo.update!(persona_name: "Hugo")
  end

  def rated(player, rating, wins: 0, losses: 0)
    Game::ArenaRating.create!(player_id: player.id, season: Game::SeasonDuels.season, rating:, wins:, losses:)
  end

  test "the ranking lists the ladder best first and the viewer's own standing" do
    rated(@hugo, 1240, wins: 2)
    rated(@lea, 1180, losses: 1)
    sign_in(@lea)

    get duel_ranking_path(locale: :en)

    assert_response :success
    assert_select ".season-ladder__rating", "1180"
    assert_select ".season-ladder__line", /#2 of the season/
    assert_select ".season-ladder__list li", 2
    assert_select ".season-ladder__list li:first-child", /Hugo.*1240/m
    assert_select ".season-ladder__list li.player-row--own", /Lea.*1180/m
  end

  test "a player without a rated duel starts at 1200, unranked, and the Duels screen links to the ranking" do
    sign_in(@lea)

    get duel_ranking_path(locale: :en)
    assert_select ".season-ladder__line", /Not ranked yet, starting at 1200/
    assert_select ".season-ladder__empty"

    get duels_path(locale: :en)
    assert_select "a.season-ranking-link[href=?]", duel_ranking_path(locale: :en), text: /Season ranking · 1200/
  end
end
