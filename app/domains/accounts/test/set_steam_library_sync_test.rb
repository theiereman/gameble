require "test_helper"
require "support/library_sync_settings"

class Accounts::SetSteamLibrarySyncTest < ActiveSupport::TestCase
  include LibrarySyncSettings

  test "a new player has the sync on" do
    assert Accounts::Player.new.steam_library_sync
    assert @player.steam_library_sync
  end

  test "turning it off stores it and publishes the player and the new value" do
    assert_equal @player, set(false).value!

    assert_not @player.reload.steam_library_sync
    assert_equal [ { player_id: @player.id, enabled: false } ], sync_events.map { it.data.symbolize_keys }
  end

  test "turning it on again stores it and publishes once more" do
    set(false).value!

    assert_equal @player, set(true).value!

    assert @player.reload.steam_library_sync
    assert_equal [ false, true ], sync_events.map { it.data.fetch(:enabled) }
  end

  test "a failure has a message in both locales" do
    %i[en fr].each do |locale|
      I18n.with_locale(locale) do
        %i[invalid_setting steam_identity_required player_required].each do |code|
          assert_not_includes Accounts::SetSteamLibrarySync.failure_message(code), "translation missing"
        end
      end
    end
  end

  test "a player loaded while off and turned on elsewhere since reports no change" do
    @player.update_column(:steam_library_sync, false)
    stale = Accounts::Player.find(@player.id)
    @player.update_column(:steam_library_sync, true)

    player = set(true, player: stale).value!

    assert_not player.saved_change_to_steam_library_sync?
    assert_empty sync_events
  end

  test "a player loaded while on and turned off elsewhere since reports the change to on" do
    stale = Accounts::Player.find(@player.id)
    @player.update_column(:steam_library_sync, false)

    player = set(true, player: stale).value!

    assert_predicate player, :saved_change_to_steam_library_sync?
    assert player.steam_library_sync
    assert_equal [ true ], sync_events.map { it.data.fetch(:enabled) }
  end
end
