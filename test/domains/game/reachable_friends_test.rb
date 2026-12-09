require "test_helper"
require_relative "../../support/live_duels"

# Who a live challenge can reach now: friends open to friends, with a page open, outside any live duel.
class Game::ReachableFriendsTest < ActiveSupport::TestCase
  include LiveDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    befriend(@lea, @hugo)
  end

  def reachable = Game::ReachableFriends.call(@lea)

  test "a friend with a page open is reachable" do
    assert_equal [ @hugo ], reachable
  end

  test "no page open, a lapsed lease or a private profile makes a friend unreachable" do
    Accounts::Presence.where(player_id: @hugo.id).delete_all
    assert_empty reachable
    Presences.open(@hugo, expires_at: 1.second.ago)
    assert_empty reachable
    Presences.open(@hugo)
    @hugo.update_columns(visibility: Accounts::Player.visibilities[:private])
    assert_empty reachable
  end

  test "a stranger is not reachable" do
    Game::Friendship.delete_all

    assert_empty reachable
  end

  test "a friend seated or invited in a live seat is not, a friend in practice or with a left seat is" do
    duel = Game::Duel.create!(state: "challenged", rules_version: 2, mode: "live", move_deadline_at: 1.minute.from_now)
    invited = Game::DuelSeat.create!(duel:, role: "opponent", player_id: @hugo.id, status: "invited", mode: "live")
    assert_empty reachable

    invited.update!(status: "left")
    assert_equal [ @hugo ], reachable

    Game::DuelSeat.create!(duel: Game::Duel.create!(mode: "practice", state: "active", rules_version: 2, shooter: "challenger", started_at: Time.current,
      first_caller: "challenger", challenger_life: 22, opponent_life: 21), role: "challenger", player_id: @hugo.id, status: "seated", mode: "practice")
    assert_equal [ @hugo ], reachable
  end
end
