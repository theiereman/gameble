require "test_helper"
require_relative "../support/singleton_stub"
require_relative "../support/steam_sign_in"

# The hub's "Communiqué de la Direction" area.
class HubDirectionCommunicationTest < ActionDispatch::IntegrationTest
  include SingletonStub
  include SteamSignIn

  setup do
    @player = accounts_players(:player)
    sign_in(@player)
  end

  test "the hub shows the screen named for assistive tech and the message of the current window, in the player's language" do
    travel_to Time.utc(2026, 12, 16, 7) do
      key = Accounts::DirectionCommunication.at.key

      get home_path(locale: :en)
      assert_select "#direction-communication[aria-label='Message from Management']"
      assert_select "#direction-communication h2", false
      assert_select "#direction-communication p", I18n.t("communications.daily.#{key}", locale: :en)

      get home_path(locale: :fr)
      assert_select "#direction-communication[aria-label='Communiqué de la Direction']"
      assert_select "#direction-communication p", I18n.t("communications.daily.#{key}", locale: :fr)
    end
  end

  test "a published communication takes the evening window in the player's language and leaves the midday one" do
    Accounts::CreateExceptionalCommunication.new.call(staff: accounts_players(:administrator), text_fr: "Tournoi ce soir", text_en: "Tournament tonight", published: true, starts_on: Date.new(2026, 12, 16)).value!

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
        css_select("#direction-communication .direction-screen__text").text
      end
    end

    assert_equal shown.(Time.utc(2026, 12, 16, 11, 59)), shown.(Time.utc(2026, 12, 16, 6))
    assert_not_equal shown.(Time.utc(2026, 12, 16, 11, 59)), shown.(Time.utc(2026, 12, 16, 12))
  end

  PERSONAL_WINDOW = Time.utc(2026, 12, 16, 12, 30)

  def personal_texts(locale = :fr)
    Game::PersonalTemplates::REGISTERS.flat_map do |register|
      Game::PlayerSituation::PRECEDENCE.flat_map { |situation| Game::PersonalTemplates.library(situation, register, locale:).values }
    end
  end

  def area_text = css_select("#direction-communication .direction-screen__text").text

  def beacon = css_select("#direction-communication [data-controller=seen]")

  test "in the personal window a player with a situation sees a personal message and the beacon of the shown day" do
    travel_to PERSONAL_WINDOW do
      get home_path(locale: :fr)

      assert_response :success
      assert_select "#direction-communication .direction-screen__from", "Direction"
      assert_select "#direction-communication h2", false
      assert_equal 1, beacon.size
      assert_match %r{\A/fr/personal-message/\w+/(direction|family)/\w+/seen\?window=#{Time.utc(2026, 12, 16).to_i}\z}, beacon.first["data-seen-url-value"]
      assert_not_includes area_text, I18n.t("communications.daily.#{Accounts::DirectionCommunication.at(PERSONAL_WINDOW, locale: :fr).key}", locale: :fr)
    end
  end

  test "a reload in the window shows the same message, before and after the beacon" do
    travel_to PERSONAL_WINDOW do
      get home_path(locale: :fr)
      first = [ area_text, beacon.first["data-seen-url-value"] ]

      post beacon.first["data-seen-url-value"], as: :json
      assert_response :no_content
      travel_to(PERSONAL_WINDOW + 4.hours)
      get home_path(locale: :fr)

      assert_equal first, [ area_text, beacon.first["data-seen-url-value"] ]
    end
  end

  test "the other windows show the daily message with no beacon" do
    [ 0, 6, 18 ].each do |hour|
      travel_to Time.utc(2026, 12, 16, hour, 30) do
        get home_path(locale: :fr)

        assert_empty beacon, "hour #{hour}"
        assert_equal I18n.t("communications.daily.#{Accounts::DirectionCommunication.at.key}", locale: :fr), area_text
      end
    end
  end

  test "an exceptional communication at 18:30 still wins and carries no beacon" do
    Accounts::CreateExceptionalCommunication.new.call(staff: accounts_players(:administrator), text_fr: "Tournoi ce soir", text_en: "Tournament tonight", published: true, starts_on: Date.new(2026, 12, 16)).value!

    travel_to Time.utc(2026, 12, 16, 18, 30) do
      get home_path(locale: :fr)
      assert_equal "Tournoi ce soir", area_text
      assert_empty beacon
    end
  end

  def screen = css_select("#direction-communication").first

  test "the screen carries the start of the window in UTC for the reader's local time" do
    travel_to Time.utc(2026, 12, 16, 14, 20) do
      get home_path(locale: :en)

      assert_select "#direction-communication time.direction-screen__time[datetime='2026-12-16T12:00:00Z'][data-controller=local-time]"
    end
  end

  test "an exceptional communication is framed in gold and a daily one is not" do
    travel_to Time.utc(2026, 12, 16, 12, 30) do
      get home_path(locale: :en)
      assert_equal "false", screen["data-exceptional"]
    end

    Accounts::CreateExceptionalCommunication.new.call(staff: accounts_players(:administrator), text_fr: "Tournoi ce soir", text_en: "Tournament tonight", published: true, starts_on: Date.new(2026, 12, 16)).value!
    travel_to Time.utc(2026, 12, 16, 18, 30) do
      get home_path(locale: :en)
      assert_equal "true", screen["data-exceptional"]
    end
  end

  test "the screen is the first block of the hub, before the menu, and not in the right column" do
    get home_path(locale: :en)

    assert_select ".hub > #direction-communication ~ .hub-menu"
    assert_select ".hub__aside #direction-communication", false
  end

  test "the screen markup the frontend tests mount" do
    travel_to Time.utc(2026, 12, 16, 7) do
      get home_path(locale: :en)

      assert_html_fixture "direction_screen", "#direction-communication"
    end
  end

  test "the daily message is rendered for typing" do
    travel_to Time.utc(2026, 12, 16, 7) do
      get home_path(locale: :en)

      assert_equal "true", screen["data-direction-screen-fresh-value"]
    end
  end

  test "a personal message is rendered for typing until its view is recorded, then whole" do
    travel_to PERSONAL_WINDOW do
      get home_path(locale: :fr)
      assert_equal "true", screen["data-direction-screen-fresh-value"]

      post beacon.first["data-seen-url-value"], as: :json
      get home_path(locale: :fr)
      assert_equal "false", screen["data-direction-screen-fresh-value"]
    end
  end

  test "a private player sees the daily message with no beacon in the personal window" do
    @player.update!(visibility: :private)

    travel_to PERSONAL_WINDOW do
      get home_path(locale: :fr)

      assert_empty beacon
      assert_equal I18n.t("communications.daily.#{Accounts::DirectionCommunication.at.key}", locale: :fr), area_text
    end
  end

  test "in the personal window an English player with a situation sees an English personal message and the beacon" do
    travel_to PERSONAL_WINDOW do
      get home_path(locale: :en)

      assert_select "#direction-communication .direction-screen__from", "Direction"
      assert_equal 1, beacon.size
      assert_match %r{\A/en/personal-message/\w+/(direction|family)/\w+/seen\?window=}, beacon.first["data-seen-url-value"]
      assert_not_includes area_text, I18n.t("communications.daily.#{Accounts::DirectionCommunication.at(PERSONAL_WINDOW, locale: :en).key}", locale: :en)
    end
  end

  test "an English player with no situation to speak of still gets the daily message" do
    travel_to PERSONAL_WINDOW do
      stub_singleton(Game::PlayerWeekFacts, :call, ->(*, **) { nil }) { get home_path(locale: :en) }

      assert_empty beacon
      assert_equal I18n.t("communications.daily.#{Accounts::DirectionCommunication.at(PERSONAL_WINDOW, locale: :en).key}", locale: :en), area_text
    end
  end

  test "a French player outside the personal window reads no facts" do
    [ 0, 6, 18 ].each do |hour|
      travel_to PERSONAL_WINDOW.change(hour: hour, min: 30) do
        stub_singleton(Game::PlayerWeekFacts, :call, ->(*, **) { flunk "facts read at #{hour}:30" }) { get home_path(locale: :fr) }

        assert_response :success
      end
    end
  end
end
