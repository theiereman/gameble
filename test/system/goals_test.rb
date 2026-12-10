require "application_system_test_case"
require_relative "../support/custom_sets"
require_relative "../support/game_packs"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"

# A player marks sets as goals from their albums or from the suggestions
# under OBJECTIFS, follows them there, and sees a goal leave with a toast once a capsule completes
# its set, after the cards are shown.
class GoalsTest < ApplicationSystemTestCase
  include CustomSets
  include GamePacks
  include GameSets
  include SteamSignIn

  setup do
    @player = accounts_players(:player)
  end

  def sign_in(player)
    sign_in_browser(player.steam_id)
  end

  def theme(key) = insert_set(unheld_cards(3), { complete: 3 }, key:, params: { "theme" => key })

  def goal_button = find("#set-album-goal .goal-button")

  def assert_focus_on_goal_button
    eventually("the focus should stay on the goal button") do
      page.evaluate_script("document.activeElement?.matches('#set-album-goal .goal-button') === true")
    end
  end

  def press_goal_button(text)
    goal_button.click
    assert_selector "#set-album-goal .goal-button", text:
    assert_focus_on_goal_button
  end

  test "a player marks a game set and a custom set from their albums, follows them under OBJECTIFS, and a removed number is taken again" do
    theme("roguelike")
    theme("horror")
    custom_set = create_custom_set(@player)
    sign_in(@player)

    visit library_set_path(locale: :en, kind: "theme", key: "roguelike")
    press_goal_button("GOAL 1 · REMOVE")
    assert_selector "#set-album-goal .goal-button[aria-label='Goal 1, Roguelike. Remove from goals']"
    assert_selector ".set-album__header #set-album-goal.goal-control--set.goal-tone--1"

    visit custom_set_path(locale: :en, token: custom_set.token)
    press_goal_button("GOAL 2 · REMOVE")

    visit library_path(locale: :en)
    within("#goals") do
      assert_selector ".goals__count", text: "2 / 5"
      assert_selector ".goal-row", count: 2
      names = all(".goal-row .goal-row__name b").map(&:text)
      assert_equal [ "Roguelike", "Mes favoris" ], names
      assert_selector ".goal-row__count", text: "0/3", count: 2
      assert_selector ".goal-row__next", text: /Only 3 more for/i, count: 2
      assert_selector ".goals__free", text: "3 free goals · mark a set from its album"
    end

    visit library_set_path(locale: :en, kind: "theme", key: "roguelike")
    press_goal_button("MARK AS GOAL")
    visit library_set_path(locale: :en, kind: "theme", key: "horror")
    press_goal_button("GOAL 1 · REMOVE")
    visit custom_set_path(locale: :en, token: custom_set.token)
    assert_selector "#set-album-goal .goal-button", text: "GOAL 2 · REMOVE"
  end
end
