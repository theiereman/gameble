require "application_system_test_case"
require_relative "../support/steam_sign_in"

# Staff add a communication that takes the hub's message from management in the evening windows.
class ExceptionalCommunicationsTest < ApplicationSystemTestCase
  include SteamSignIn

  teardown { travel_back }

  test "an administrator publishes a communication that the hub shows in the 18:00 window and not in the midday one" do
    mock_steam_sign_in(accounts_players(:administrator).steam_id)
    sign_in_browser
    visit back_office_exceptional_communications_path(locale: :en)

    within("[data-communication-new]") do
      fill_in "Text in French", with: "Tournoi ce soir"
      fill_in "Text in English", with: "Tournament tonight"
      click_on "Save the communication"
    end
    assert_text "The communication is saved."

    evening = Time.current.utc.tomorrow.change(hour: 18, min: 30)
    travel_to(evening)
    visit home_path(locale: :en)
    assert_selector "#direction-communication p", text: "Tournament tonight"

    travel_to(evening.change(hour: 12, min: 30))
    visit home_path(locale: :en)
    assert_selector "#direction-communication p", text: /\S/
    assert_no_selector "#direction-communication p", text: "Tournament tonight"
  end
end
