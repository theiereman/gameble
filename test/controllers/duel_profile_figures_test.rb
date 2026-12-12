require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"
require_relative "../../app/domains/game/test/support/lanes_scores"

# The duel figures the profiles show and leave out: the head-to-head with a friend, the public record and lanes feats,
# and no duel figure on the player's own activity nor on a profile without finished lanes duels.
class DuelProfileFiguresTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LiveDuels
  include LanesScores

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @lea.update!(persona_name: "Léa")
    @hugo.update!(persona_name: "Hugo")
    befriend_online(@lea, @hugo)
    complete_deck(@lea, "Lea")
    complete_deck(@hugo, "Hugo")
  end

  def finish_shooting_duels(wins:, losses:)
    Array.new(wins, "challenger").push(*Array.new(losses, "opponent")).each do |result|
      duel = start_duel(@lea, @hugo)
      duel.seats.update_all(status: "left")
      duel.update!(state: "finished", result:, ended_at: Time.current, challenger_score: 6, opponent_score: 4,
        rules_version: 2, challenger_life: 3, opponent_life: 3, shooter: "challenger", ending: "life")
    end
  end

  def figures = css_select(".profile-figure").map { it.text.squish }

  test "the player's own page and a friend's public profile show no duel figure without a finished duel" do
    sign_in(@lea)

    [ me_path(locale: :en), brother_path(locale: :en, token: @hugo.token) ].each do |path|
      get path
      assert_response :success
      assert figures.any? { it.match?(/Capsules opened/i) }, path
      assert figures.none? { it.match?(/Duel/i) }, path
    end
  end

  test "a friend's profile reads the head-to-head, and the public profiles the record and the lanes feats" do
    finish_shooting_duels(wins: 5, losses: 4)
    win_on_points(start_duel(@lea, @hugo), challenger_score: 7, opponent_score: 4)
    win_on_points(start_duel(@lea, @hugo), challenger_score: 5, opponent_score: 4)
    sign_in(@lea)

    get friend_profile_path(locale: :en, token: @hugo.token)
    assert_select ".friend-profile__count", /You 7 – 4 Hugo/i

    get friend_profile_path(locale: :fr, token: @hugo.token)
    assert_select ".friend-profile__count", /Vous 7 – 4 Hugo/i

    get brother_path(locale: :en, token: @hugo.token)
    assert figures.any? { it.match?(/Wins ?4/i) }, figures.inspect
    assert figures.any? { it.match?(/Losses ?7/i) }, figures.inspect

    get brother_path(locale: :fr, token: @lea.token)
    assert figures.any? { it.match?(/Plus gros écart ?3/i) }, figures.inspect
    assert figures.any? { it.match?(/Victoires d'un point ?1/i) }, figures.inspect
  end
end
