require "test_helper"
require_relative "../../support/custom_sets"
require_relative "../../support/library_sync_settings"
require_relative "../../../app/domains/game/test/support/custom_set_reads"
require_relative "../../../app/domains/accounts/test/support/player_lookups"

class Accounts::SteamLibrarySetErasureTest < ActiveSupport::TestCase
  include CustomSets
  include LibrarySyncSettings
  include CustomSetReads
  include PlayerLookups

  def writes = Accounts::PlayerDirectory.call.maximum(:updated_at).to_f + Rails.configuration.event_store.read.count + custom_set_count

  test "setting the value the player already has writes nothing and publishes nothing" do
    assert_no_difference(-> { writes }) { assert_equal @player, set(true).value! }

    set(false).value!
    assert_no_difference(-> { writes }) { assert_equal @player, set(false).value! }
    assert_equal 1, sync_events.size
  end

  [ nil, "", "on", "true", 1, 0, [ true ] ].each do |enabled|
    test "#{enabled.inspect} is refused and changes nothing" do
      assert_no_difference(-> { writes }) { assert_equal Dry::Monads::Failure(:invalid_setting), set(enabled) }
      assert @player.reload.steam_library_sync
    end
  end

  test "no player, an unsaved player and a banned one are refused" do
    assert_no_difference(-> { writes }) do
      assert_equal Dry::Monads::Failure(:player_required), set(false, player: nil)
      assert_equal Dry::Monads::Failure(:player_required), set(false, player: unsaved_player)
      assert_equal Dry::Monads::Failure(:player_required), set(false, player: accounts_players(:banned))
    end
  end

  test "a player without a Steam identity is refused and nothing is written" do
    @player.identities.where(provider: "steam").delete_all

    assert_no_difference(-> { writes }) { assert_equal Dry::Monads::Failure(:steam_identity_required), set(false) }
    assert @player.reload.steam_library_sync
  end

  test "turning it off erases the library set and its games in the same change, and nothing else" do
    library_set = create_library_set(@player)
    custom_set = create_custom_set(@player)
    theirs = create_library_set(accounts_players(:moderator))

    set(false).value!

    assert_not custom_set?(library_set.id)
    assert_equal 0, custom_set_game_count(library_set.id)
    assert custom_set?(custom_set.id)
    assert_equal 3, custom_set_game_count(theirs.id)
  end

  test "turning it on erases nothing" do
    library_set = create_library_set(@player)
    @player.update_column(:steam_library_sync, false)

    set(true).value!

    assert custom_set?(library_set.id)
  end
end
