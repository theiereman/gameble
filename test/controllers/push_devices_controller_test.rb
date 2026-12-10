require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/accounts/test/support/presence_records"

class PushDevicesControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include PresenceRecords

  setup { @player = accounts_players(:player) }

  test "a signed-in app registers its device in the locale it is browsing" do
    sign_in(@player)

    post push_devices_path(locale: :fr), params: { platform: "google", token: "fcm-token" }

    assert_response :no_content
    device = sole_push_device
    assert_equal [ @player.id, "google", "fcm-token", "fr" ], [ device.player_id, device.platform, device.token, device.locale ]
  end

  test "a malformed device is refused" do
    sign_in(@player)

    post push_devices_path(locale: :en), params: { platform: "nokia", token: "x" }

    assert_response :unprocessable_entity
    assert_equal 0, push_device_count
  end

  test "a visitor cannot register a device" do
    post push_devices_path(locale: :en), params: { platform: "apple", token: "apns-token" }

    assert_equal 0, push_device_count
  end

  test "another player signing in over a session forgets the device of the previous one" do
    sign_in(@player)
    post push_devices_path(locale: :en), params: { platform: "apple", token: "apns-token" }

    sign_in(accounts_players(:moderator))

    assert_equal 0, push_device_count
  end

  test "the app is asked for its device again a day after it registered, so a lost link is restored" do
    app = { "User-Agent" => "Hotwire Native iOS; Turbo Native iOS; bridge-components: [push-permission]" }
    asking = "[data-controller='bridge--push-permission'][data-bridge--push-permission-ask-once-value=true]"
    sign_in(@player)
    post push_devices_path(locale: :en), params: { platform: "apple", token: "apns-token" }, headers: app

    get booster_path(locale: :en), headers: app
    assert_select asking, 0

    travel 1.day + 1.minute
    get booster_path(locale: :en), headers: app
    assert_select asking
  end

  test "signing out forgets the device this session registered, so it no longer gets the player's notifications" do
    sign_in(@player)
    post push_devices_path(locale: :en), params: { platform: "apple", token: "apns-token" }

    delete session_path

    assert_equal 0, push_device_count
  end
end
