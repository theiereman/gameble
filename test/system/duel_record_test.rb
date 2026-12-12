require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"

# Léa wins one duel against Hugo and loses another: only a browser lays her record and her last duels out.
class DuelRecordSystemTest < ApplicationSystemTestCase
  include SteamSignIn
  include LiveDuels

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

  def top_of(selector) = evaluate_script("document.querySelector(#{selector.to_json}).getBoundingClientRect().top")

  test "the Duels screen stacks the last duels under the record on a desktop and a phone, a row opening its result" do
    won = play_a_duel("challenger")
    play_a_duel("opponent")
    sign_in_browser(@lea.steam_id)
    visit duels_path(locale: :en)

    assert_selector ".duel-history__row", count: 2
    assert_operator top_of(".duel-history"), :>, top_of(".duel-record")
    resize_to(*PHONE)
    assert_operator top_of(".duel-history"), :>, top_of(".duel-record")
    resize_to(*SCREEN_SIZE)

    find(".duel-history__row[href='#{duel_path(locale: :en, token: won.token)}']").click
    assert_selector "#duel-result-heading", text: /Win against Hugo/
    assert_current_path duel_path(locale: :en, token: won.token)
  end
end
