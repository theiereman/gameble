require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"

class LanesDuelsScreenTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LanesDuels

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

  test "the challenge sheet says in one line how to play without the live clock" do
    %i[fr en].each do |locale|
      get duels_path(locale:)

      assert_select "#challenge-friend-sheet .duel-challenge__clockless", I18n.t("duels.without_clock", locale:)
    end
  end
end
