require "test_helper"
require "support/push_device_registrations"

class Accounts::PushDevicesTest < ActiveSupport::TestCase
  include PushDeviceRegistrations

  test "a player registers the device of their app, with its platform and locale" do
    device = register.value!

    assert_equal [ @player.id, "apple", "apns-token-1", "fr" ], [ device.player_id, device.platform, device.token, device.locale ]
    assert_equal [ device ], Accounts::PushDevicesOf.call([ @player.id ])
  end

  test "registering the same token again moves it to the player now signed in, without a second row" do
    register
    register(player: @other, locale: "en")

    device = Accounts::PushDevice.sole
    assert_equal [ @other.id, "en" ], [ device.player_id, device.locale ]
  end

  test "an unknown platform, an empty or oversized token and an unknown locale are refused" do
    assert_equal :invalid_push_device, register(platform: "windows").failure
    assert_equal :invalid_push_device, register(token: "").failure
    assert_equal :invalid_push_device, register(token: "a" * (Accounts::PushDevice::TOKEN_LENGTH + 1)).failure
    assert_equal :invalid_push_device, register(locale: "de").failure
    assert_equal :invalid_push_device, register(platform: [ "apple" ]).failure
    assert_equal 0, Accounts::PushDevice.count
  end

  test "a visitor or a banned player cannot register a device" do
    assert_equal :player_required, register(player: nil).failure
    assert_equal :player_required, register(player: accounts_players(:banned)).failure
  end

  test "forgetting a token drops its device" do
    register

    assert Accounts::ForgetPushDevice.new.call(token: "apns-token-1").success?
    assert_equal 0, Accounts::PushDevice.count
    assert_equal :invalid_push_device, Accounts::ForgetPushDevice.new.call(token: nil).failure
  end

  test "the devices of a banned or deleted player are not read" do
    register
    @player.update!(banned_at: Time.current)

    assert_empty Accounts::PushDevicesOf.call([ @player.id ])
  end

  test "a device the app has not confirmed for longer than a session lasts is not read" do
    register

    travel(Accounts::PushDevice::LEASE + 1.minute) { assert_empty Accounts::PushDevicesOf.call([ @player.id ]) }
  end

  test "registering again, even unchanged, renews the device" do
    register
    travel Accounts::PushDevice::LEASE - 1.day
    register

    travel(2.days) { assert_equal 1, Accounts::PushDevicesOf.call([ @player.id ]).size }
  end

  test "the lease of a device is the lifetime of a session" do
    assert_equal Rails.application.config.session_options[:expire_after], Accounts::PushDevice::LEASE
  end

  test "banning a player drops their devices, so an unban does not bring them back" do
    register

    assert Accounts::BanPlayer.new.call(staff: @other, player: @player, reason: "cheating").success?
    assert_equal 0, Accounts::PushDevice.count
  end

  test "deleting the account deletes its devices" do
    register

    assert Accounts::DeletePlayer.new.call(player: @player).success?
    assert_equal 0, Accounts::PushDevice.count
  end
end
