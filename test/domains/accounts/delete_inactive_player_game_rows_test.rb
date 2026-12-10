require "test_helper"
require_relative "../../support/inactive_accounts"
require_relative "../../../app/domains/game/test/support/friendships"
require_relative "../../../app/domains/game/test/support/game_packs"

class Accounts::DeleteInactivePlayerGameRowsTest < ActiveSupport::TestCase
  include InactiveAccounts
  include Friendships
  include GamePacks

  test "a player last seen three years and a second ago is deleted as they would delete themselves, their game released" do
    Game::FillBank.new.call(player: @player).value!
    invite!(@player, accounts_players(:moderator), status: "pending")
    invite!(accounts_players(:administrator), @player, status: "pending")
    last_seen!(@player, 3.years + 1.second)

    assert_equal @player, delete_inactive_player.value!

    @player.reload
    assert_predicate @player, :deleted?
    assert_nil @player.steam_id
    assert_nil @player.last_seen_at
    assert_equal [ { player_id: @player.id } ], deleted_events(@player).map(&:data)
    assert_equal 0, pack_count(@player)
    assert_equal 0, invitation_count_naming(@player)
  end
end
