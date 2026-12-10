require "test_helper"
require "support/live_duels"
require_relative "../../accounts/test/support/player_records"
require_relative "../../accounts/test/support/presence_records"

# Who a live challenge can reach now: friends open to friends, with a page open, outside any live duel.
class Game::ReachableFriendsTest < ActiveSupport::TestCase
  include LiveDuels
  include PlayerRecords
  include PresenceRecords

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    befriend_online(@lea, @hugo)
  end

  def reachable = Game::ReachableFriends.call(@lea)

  test "a friend with a page open is reachable" do
    assert_equal [ @hugo ], reachable
  end

  test "no page open, a lapsed lease or a private profile makes a friend unreachable" do
    forget_presence(@hugo)
    assert_empty reachable
    Presences.open(@hugo, expires_at: 1.second.ago)
    assert_empty reachable
    Presences.open(@hugo)
    force_visibility(@hugo, :private)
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
