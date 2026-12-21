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
    assert_select ".season-ladder__fact dd" do |facts|
      assert_equal %w[1180 #2 0 1 0], facts.map(&:text)
    end
    assert_select ".season-ladder__list li", 2
    assert_select ".season-ladder__list li:first-child", /Hugo.*1240/m
    assert_select ".season-ladder__list li.player-row--own", /Lea.*1180/m
  end

  test "a player without a rated duel starts at 1200, unranked, and the Duels screen links to the ranking" do
    sign_in(@lea)

    get duel_ranking_path(locale: :en)
    assert_select ".season-ladder__fact dd" do |facts|
      assert_equal %w[1200 Unranked 0 0 0], facts.map(&:text)
    end
    assert_select ".season-ladder__empty"

    get duels_path(locale: :en)
    assert_select "a.season-ranking-link[href=?]", duel_ranking_path(locale: :en), text: /Season ranking · 1200/
  end
end
