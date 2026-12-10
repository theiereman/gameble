require "test_helper"
require_relative "../../support/inactive_accounts"

class Accounts::DeleteInactivePlayerGameRowsTest < ActiveSupport::TestCase
  include InactiveAccounts

  def invitations_of(player)
    Game::Invitation.where(sender_id: player.id).or(Game::Invitation.where(recipient_id: player.id))
  end

  test "a player last seen three years and a second ago is deleted as they would delete themselves, their game released" do
    Game::FillBank.new.call(player: @player).value!
    Game::Invitation.create!(sender_id: @player.id, recipient_id: accounts_players(:moderator).id, status: "pending")
    Game::Invitation.create!(sender_id: accounts_players(:administrator).id, recipient_id: @player.id, status: "pending")
    seen(@player, 3.years + 1.second)

    assert_equal @player, delete.value!

    @player.reload
    assert_predicate @player, :deleted?
    assert_nil @player.steam_id
    assert_nil @player.last_seen_at
    assert_equal [ { player_id: @player.id } ], deleted_events(@player).map(&:data)
    assert_equal 0, Game::Pack.where(player_id: @player.id).count
    assert_empty invitations_of(@player)
  end
end
