require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"

# The staff journey through the duel figures: the current rules first, then the shooting rules from the version list.
class BackOfficeDuelsTest < ApplicationSystemTestCase
  include SteamSignIn
  include LanesDuels

  setup { befriended_with_decks }

  test "staff read the lanes figures, then the shooting duel's" do
    lanes = rigged_lanes_duel(challenger: [ 10, 1 ], opponent: [ 1, 1 ])
    play_lanes_turn(lanes, challenger: [ [ 0, 1 ] ])
    end_duel(lanes)
    end_duel(duel_of(:shooting))
    sign_in_browser(@hugo.steam_id)

    visit back_office_duels_path(locale: :en)

    assert_selector "[data-duel-figures=live] [data-duel-figure=mean_gap]", exact_text: "10.0"
    assert_selector "[data-duel-styles=size] [data-duel-style='8'] [data-duel-figure=duels]", exact_text: "0"

    select ShootingRulesInForce::VERSION.to_s, from: "Rules version"
    click_button "Show"

    assert_selector "[data-duel-figures=live] [data-duel-figure=finished]", exact_text: "1"
    assert_selector "[data-duel-figures=live] [data-duel-figure=shots_per_duel]", exact_text: "0.0"
  end
end
