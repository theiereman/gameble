require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"

class DuelRankingsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Decks

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @lea.update!(persona_name: "Lea")
    @hugo.update!(persona_name: "Hugo")
  end

  test "the ranking lists the ladder best first and the viewer's own standing" do
    rated_in_season(@hugo, 1240, wins: 2)
    rated_in_season(@lea, 1180, losses: 1)
    sign_in(@lea)

    get duel_ranking_path(locale: :en)

    assert_response :success
    assert_select ".org-place__title", "2nd place"
    assert_equal %w[1,180 0 1 0], css_select(".org-place__value").map(&:text)
    assert_select ".register__rows li", 2
    assert_select ".register__rows li:first-child", /Hugo.*1,240/m
    assert_select ".register__rows li.player-row--own", /Lea.*1,180/m
  end

  test "a player without a rated duel starts at 1200, unranked, and the Duels screen links to the ranking" do
    sign_in(@lea)

    get duel_ranking_path(locale: :en)
    assert_select ".org-place__title", "Unranked"
    assert_equal %w[1,200 0 0 0], css_select(".org-place__value").map(&:text)
    assert_select ".register__rows", 0

    get duels_path(locale: :en)
    assert_select "a.season-ranking-link[href=?]", duel_ranking_path(locale: :en), text: /Ranking\s+Season 1\s+1,200/
  end
end
