require "test_helper"
require_relative "../support/steam_sign_in"

# The hub's "Communiqué de la Direction" area.
class HubDirectionCommunicationTest < ActionDispatch::IntegrationTest
  include SteamSignIn

  setup do
    @player = accounts_players(:player)
    sign_in(@player)
  end

  test "the hub shows the heading and the message of the current window, in the player's language" do
    travel_to Time.utc(2026, 12, 16, 13) do
      key = Accounts::DirectionCommunication.at.key

      get home_path(locale: :en)
      assert_select "#direction-communication h2", "Message from Management"
      assert_select "#direction-communication p", I18n.t("communications.daily.#{key}", locale: :en)

      get home_path(locale: :fr)
      assert_select "#direction-communication h2", "Communiqué de la Direction"
      assert_select "#direction-communication p", I18n.t("communications.daily.#{key}", locale: :fr)
    end
  end

  test "a published communication takes the evening window in the player's language and leaves the midday one" do
    Accounts::CreateExceptionalCommunication.new.call(staff: accounts_players(:administrator), text_fr: "Tournoi ce soir", text_en: "Tournament tonight", published: true).value!

    travel_to Time.utc(2026, 12, 16, 18, 30) do
      get home_path(locale: :en)
      assert_select "#direction-communication p", "Tournament tonight"
      get home_path(locale: :fr)
      assert_select "#direction-communication p", "Tournoi ce soir"
    end
    travel_to Time.utc(2026, 12, 16, 12, 30) do
      get home_path(locale: :en)
      assert_select "#direction-communication p", text: "Tournament tonight", count: 0
    end
  end

  test "the message changes at the start of the next window and not before" do
    shown = lambda do |time|
      travel_to(time) do
        get home_path(locale: :en)
        assert_response :success
        css_select("#direction-communication p").text
      end
    end

    assert_equal shown.(Time.utc(2026, 12, 16, 11, 59)), shown.(Time.utc(2026, 12, 16, 6))
    assert_not_equal shown.(Time.utc(2026, 12, 16, 11, 59)), shown.(Time.utc(2026, 12, 16, 12))
  end
end
