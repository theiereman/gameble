require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"
require_relative "../support/html_fixtures"

class LanesDuelsScreenTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LanesDuels
  include HtmlFixtures

  setup do
    befriended_with_decks
    sign_in(@lea)
  end

  test "a live lanes duel is resumed from the screen, beside the practice entry" do
    duel = duel_of(:lanes)

    get duels_path(locale: :en)

    assert_select ".duel-agenda a[href=?]", duel_path(token: duel.token, locale: :en), I18n.t("duels.agenda.resume", locale: :en)
    assert_select ".duel-practice form[action=?]", duel_practice_path(locale: :en)
  end

  test "a finished duel of each rules version is listed in the recent duels" do
    finished = %i[rounds shooting lanes].map { end_duel(duel_of(it)) }

    get duels_path(locale: :en)

    finished.each { assert_select ".duel-history a[href=?]", duel_path(token: it.token, locale: :en) }
    assert_select ".duel-agenda", false
  end

  test "a finished lanes duel is named with its score, or as a forfeit won" do
    @hugo.update!(persona_name: "Hugo")
    scored = end_duel(duel_of(:lanes))
    scored.update_columns(challenger_score: 31, opponent_score: 24)
    end_by_absence(duel_of(:lanes))

    get duels_path(locale: :en)

    assert_equal [ "Win against Hugo by forfeit", "Win against Hugo on points, 31 to 24" ],
      css_select(".duel-history__row .visually-hidden").map(&:text)
  end

  test "the challenge sheet says in one line how to play without the live clock" do
    %i[fr en].each do |locale|
      get duels_path(locale:)

      assert_select "#challenge-friend-sheet .duel-challenge__clockless", I18n.t("duels.without_clock", locale:)
    end
  end

  test "the tutorial states the rules the duels play by, in six steps with a video of each in the page's language" do
    %i[fr en].each do |locale|
      get duels_path(locale:)

      assert_select ".duel-tutorial__opener[href='#duel-tutorial']", I18n.t("duels.tutorial.button", locale:)
      assert_select "#duel-tutorial .duel-tutorial__step", 6
      assert_select "#duel-tutorial video[data-src*=?]", "-#{locale}", 6
      assert_select "#duel-tutorial .duel-tutorial__captions", text: /85/
      assert_select "#duel-tutorial .duel-tutorial__captions", text: /20, 20, 21/
    end
    assert_html_fixture "duel_tutorial", ".duel-tutorial"
  end
end
