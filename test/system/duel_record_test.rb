require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"
require_relative "../../app/domains/game/test/support/lanes_scores"

# Léa wins one duel against Hugo and loses another: her profile's activity shows no duel figure, her Duels screen shows
# the record and the two last duels, and a row opens its result.
class DuelRecordSystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include LiveDuels
  include LanesScores

  PHONE = [ 390, 844 ].freeze

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @lea.update!(persona_name: "Léa")
    @hugo.update!(persona_name: "Hugo")
    befriend_online(@lea, @hugo)
    complete_deck(@lea, "Lea")
    complete_deck(@hugo, "Hugo")
    Game::MarkAllocationSeen.new.call(player: @lea).value!
  end

  teardown { resize_to(*SCREEN_SIZE) }

  def play_a_duel(result)
    duel = start_duel(@lea, @hugo)
    10.times { play_round(duel) }
    duel.reload.update!(result:, challenger_score: result == "challenger" ? 6 : 4, opponent_score: result == "challenger" ? 4 : 6)
    duel
  end

  def finish_beta_duels(wins:, losses:)
    Array.new(wins, "challenger").push(*Array.new(losses, "opponent")).each do |result|
      duel = start_duel(@lea, @hugo)
      duel.seats.update_all(status: "left")
      duel.update!(state: "finished", result:, ended_at: Time.current, challenger_score: 6, opponent_score: 4,
        rules_version: Game::ShootingRules.version, challenger_life: 3, opponent_life: 3, shooter: "challenger", ending: "life")
    end
  end

  def left_of(selector) = evaluate_script("document.querySelector(#{selector.to_json}).getBoundingClientRect().left")

  def top_of(selector) = evaluate_script("document.querySelector(#{selector.to_json}).getBoundingClientRect().top")

  test "the profile leaves the duels out, the Duels screen shows a win and a loss, a row opens its result" do
    won = play_a_duel("challenger")
    lost = play_a_duel("opponent")
    sign_in_browser(@lea.steam_id)

    visit me_path(locale: :en)
    assert_selector ".profile-figure", text: /Capsules opened/i
    assert_no_selector ".profile-figure", text: /Duel/i

    visit duels_path(locale: :en)
    assert_selector ".duel-record__line", text: "Duels: 0 wins, 0 losses, 0 draws", visible: :all
    assert_selector ".duel-history__row", count: 2
    assert_selector ".duel-history__item:first-child", text: "Loss against Hugo"
    assert_operator top_of(".duel-history"), :>, top_of(".duel-record")

    resize_to(*PHONE)
    assert_operator top_of(".duel-history"), :>, top_of(".duel-record")
    resize_to(*SCREEN_SIZE)

    find(".duel-history__row[href='#{duel_path(locale: :en, token: won.token)}']").click
    assert_selector "#duel-result-heading", text: /Win against Hugo/
    assert_current_path duel_path(locale: :en, token: won.token)
    assert_no_selector "a[href='#{duel_path(locale: :en, token: lost.token)}']"
  end

  test "a friend's profile reads the head-to-head, and the public profiles the record and the lanes feats" do
    finish_beta_duels(wins: 5, losses: 4)
    win_on_points(start_duel(@lea, @hugo), challenger_score: 7, opponent_score: 4)
    win_on_points(start_duel(@lea, @hugo), challenger_score: 5, opponent_score: 4)
    sign_in_browser(@lea.steam_id)

    visit friend_profile_path(locale: :en, token: @hugo.token)
    assert_selector ".friend-profile__count", text: /You 7 – 4 Hugo/i

    visit brother_path(locale: :en, token: @hugo.token)
    assert_selector ".profile-figure", text: /Wins\s*4/i
    assert_selector ".profile-figure", text: /Losses\s*7/i

    visit friend_profile_path(locale: :fr, token: @hugo.token)
    assert_selector ".friend-profile__count", text: /Vous 7 – 4 Hugo/i

    visit brother_path(locale: :fr, token: @lea.token)
    assert_selector ".profile-figure", text: /Plus gros écart\s*3/i
    assert_selector ".profile-figure", text: /Victoires d'un point\s*1/i
  end
end
