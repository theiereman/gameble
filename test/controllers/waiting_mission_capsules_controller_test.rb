require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/mission_records"

# The Missions panel's waiting line, and the one press that collects every capsule it counts.
class WaitingMissionCapsulesControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include GamePacks
  include MissionRecords
  include SteamSignIn

  WAITING = "#missions > .missions__waiting:first-child".freeze

  setup do
    @player = accounts_players(:player)
    @day = mission_day("capsules", "daily_pixel", "practice_duel")
    travel_to(@day.in_time_zone("UTC") + 12.hours + 58.minutes)
    sign_in(@player)
  end

  def leave_yesterdays = mission_completion!(@player, mission_keys_on(@day - 1).first, day: @day - 1)
  def leave_last_weeks = mission_completion!(@player, "weekly_capsules", day: @day.beginning_of_week(:monday) - 7)

  def leave_two
    leave_yesterdays
    leave_last_weeks
  end

  def panel = "turbo-stream[action=replace][target=missions] template"

  def stream_collection(locale: :en)
    post waiting_mission_capsules_path(locale:), as: :turbo_stream
    assert_response :success
    assert_equal Mime[:turbo_stream], response.media_type
  end

  def assert_toast(tone, message)
    assert_select "turbo-stream[action=append][target=toasts] template .toast.toast--#{tone} .toast__message", message
  end

  def assert_waiting_line(locale, text, spoken)
    get home_path(locale:)
    assert_select WAITING do
      assert_select ".missions__name", text
      button = css_select("#{WAITING} form[action='/#{locale}/missions/waiting'][method=post] button").sole
      assert_equal [ I18n.t("missions.panel.collect", locale:), spoken ], [ button.text.strip, button["aria-label"] ]
    end
  end

  test "the panel opens on the count of waiting capsules, in both languages, and has no such line when none waits" do
    mission_completion!(@player, "capsules", day: @day)
    get home_path(locale: :fr)
    assert_select "#missions .missions__waiting", 0

    leave_yesterdays
    assert_waiting_line :fr, "1 capsule en attente", "Récupérer 1 capsule en attente"
    assert_waiting_line :en, "1 capsule waiting", "Collect 1 waiting capsule"

    leave_last_weeks
    assert_waiting_line :fr, "2 capsules en attente", "Récupérer 2 capsules en attente"
    assert_waiting_line :en, "2 capsules waiting", "Collect 2 waiting capsules"
  end

  test "one press collects a daily and a weekly capsule: the line goes, the panel is marked for the flight and the reserve counts both" do
    leave_two

    stream_collection(locale: :fr)

    assert_equal %w[daily_mission weekly_mission], mission_packs(@player).pluck(:kind).sort
    marked = css_select("#{panel} [data-bonus-arc-collected]").sole
    assert_equal [ "missions", "waiting" ], [ marked["id"], marked["data-mission-line"] ]
    assert_equal 2, JSON.parse(marked["data-bonus-arc-bank"])["special"]
    assert_select "#{panel} .missions__waiting", 0
    assert_select "turbo-stream[action=replace][target=packs-chip] template .packs-chip__special-count", "2"
    assert_toast :notice, "2 capsules de mission rejoignent votre réserve."
  end

  test "without Turbo, a collection leads back to the hub with its message, for one capsule or for two" do
    { 1 => "A mission capsule joins your reserve.", 2 => "2 mission capsules join your reserve." }.each do |count, message|
      mission_keys_on(@day - count).first(count).each { mission_completion!(@player, it, day: @day - count) }

      post waiting_mission_capsules_path(locale: :en)

      assert_redirected_to home_path(locale: :en)
      assert_equal message, flash[:notice]
    end
  end

  test "a line left open past the fourteen days is refused, gives nothing, and the panel comes back without it" do
    leave_two
    get home_path(locale: :fr)
    assert_select WAITING

    travel 15.days
    { fr: "Aucune capsule de mission ne vous attend.", en: "No mission capsule is waiting for you." }.each do |locale, message|
      stream_collection(locale:)

      assert_toast :alert, message
      assert_select "#{panel} .missions__waiting, #{panel} [data-bonus-arc-collected]", 0
      assert_equal mission_keys_on(@day + 15), css_select("#{panel} [data-missions-section=daily] [data-mission-line]").map { it["data-mission-line"] }.without("daily_capsule")
    end
    assert_equal 0, mission_pack_count(@player)
  end

  test "with no season published the collection is refused and the line stays" do
    leave_two
    catalog_seasons(:one).update_columns(status: "draft", published_at: nil)

    stream_collection

    assert_toast :alert, "No card season is open. Come back later for your mission capsule."
    assert_select "#{panel} .missions__waiting .missions__name", "2 capsules waiting"
    assert_equal 0, mission_pack_count(@player)
  end

  test "a visitor's collection is sent away and gives nothing" do
    leave_two
    delete session_path

    assert_no_difference(-> { pack_count }) { post waiting_mission_capsules_path(locale: :en) }

    assert_redirected_to home_path(locale: :en)
  end

  test "more than 5 collections a minute by one player are sent back with their own message" do
    with_counting_rate_limit(WaitingMissionCapsulesController) do
      6.times { post waiting_mission_capsules_path(locale: :en) }
    end

    assert_redirected_to home_path(locale: :en)
    assert_equal "Too many attempts in a minute. Try again in a moment.", flash[:alert]
  end

  test "the panel whose only button is the waiting line's is captured for the browser tests" do
    Game::CollectDailyBonus.new.call(player: @player).value!
    leave_two

    get home_path(locale: :en)

    assert_select "#missions .button", 1
    assert_html_fixture "missions_waiting", "#missions"
  end
end
