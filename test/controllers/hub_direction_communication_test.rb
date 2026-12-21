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

  test "the hub shows the note named for assistive tech and the message of the current window, in the player's language" do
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
        css_select("#direction-communication .service-note__text").text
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

  def area_text = css_select("#direction-communication .service-note__text").text

  def beacon = css_select("#direction-communication[data-service-note-seen-url-value]")

  test "in the personal window a player with a situation sees a personal message and the beacon of the shown day" do
    travel_to PERSONAL_WINDOW do
      get home_path(locale: :fr)

      assert_response :success
      assert_select "#direction-communication h2", false
      assert_equal 1, beacon.size
      assert_match %r{\A/fr/personal-message/\w+/(direction|family)/\w+/seen\?window=#{Time.utc(2026, 12, 16).to_i}\z}, beacon.first["data-service-note-seen-url-value"]
      assert_not_includes area_text, I18n.t("communications.daily.#{Accounts::DirectionCommunication.at(PERSONAL_WINDOW, locale: :fr).key}", locale: :fr)
    end
  end

  test "a reload in the window shows the same message, before and after the beacon" do
    travel_to PERSONAL_WINDOW do
      get home_path(locale: :fr)
      first = [ area_text, beacon.first["data-service-note-seen-url-value"] ]

      post beacon.first["data-service-note-seen-url-value"], as: :json
      assert_response :no_content
      travel_to(PERSONAL_WINDOW + 4.hours)
      get home_path(locale: :fr)

      assert_equal first, [ area_text, beacon.first["data-service-note-seen-url-value"] ]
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

  def note = css_select("#direction-communication").first

  def title = css_select("#direction-communication .service-note__title").text

  test "the note is numbered by its window, and an exceptional one keeps its number when it comes back" do
    travel_to Time.utc(2026, 12, 1, 7) do
      get home_path(locale: :fr)
      assert_equal "Note de service n° 2", title
    end

    Accounts::CreateExceptionalCommunication.new.call(staff: accounts_players(:administrator), text_fr: "Tournoi ce soir", text_en: "Tournament tonight", published: true, starts_on: Date.new(2026, 12, 2)).value!

    [ 6, 18 ].each do |hour|
      travel_to Time.utc(2026, 12, 2, hour, 30) do
        get home_path(locale: :en)
        assert_equal "Staff memo no. 6", title
      end
    end
  end

  test "an exceptional note is gold and a daily one is not" do
    travel_to Time.utc(2026, 12, 16, 12, 30) do
      get home_path(locale: :en)
      assert_equal "false", note["data-exceptional"]
    end

    Accounts::CreateExceptionalCommunication.new.call(staff: accounts_players(:administrator), text_fr: "Tournoi ce soir", text_en: "Tournament tonight", published: true, starts_on: Date.new(2026, 12, 16)).value!
    travel_to Time.utc(2026, 12, 16, 18, 30) do
      get home_path(locale: :en)
      assert_equal "true", note["data-exceptional"]
    end
  end

  test "the note sits under the showcase, not in the side columns" do
    get home_path(locale: :en)

    assert_select ".hub__center > #direction-communication"
    assert_select ".hub__aside #direction-communication", false
  end

  test "a folded note stays folded until the next one, and can be opened again" do
    travel_to Time.utc(2026, 12, 16, 7) do
      get home_path(locale: :en)
      assert_equal "true", note["data-open"]
      id = note["data-service-note-note-value"]

      post service_note_fold_path(locale: :en), params: { note: id, folded: true }, as: :json
      assert_response :no_content
      get home_path(locale: :en)
      assert_equal "false", note["data-open"]
      assert_select "#direction-communication button[aria-expanded=false]"

      post service_note_fold_path(locale: :en), params: { note: id, folded: false }, as: :json
      get home_path(locale: :en)
      assert_equal "true", note["data-open"]
      post service_note_fold_path(locale: :en), params: { note: id, folded: true }, as: :json
    end

    travel_to Time.utc(2026, 12, 17, 7) do
      get home_path(locale: :en)
      assert_equal "true", note["data-open"]
    end
  end

  test "a note that does not exist is refused" do
    post service_note_fold_path(locale: :en), params: { note: "nonsense", folded: true }, as: :json

    assert_response :unprocessable_content
  end

  test "the note markup the frontend tests mount" do
    travel_to Time.utc(2026, 12, 16, 7) do
      get home_path(locale: :en)

      assert_html_fixture "service_note", "#direction-communication"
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

      assert_equal 1, beacon.size
      assert_match %r{\A/en/personal-message/\w+/(direction|family)/\w+/seen\?window=}, beacon.first["data-service-note-seen-url-value"]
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
