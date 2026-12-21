require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"

class Game::Squads::HandOverSquadLeadershipTest < ActiveSupport::TestCase
  include GamePacks
  include SquadFixtures

  setup do
    @world = build_squad_world
    @leader = @world.public_members.first
  end

  def hand_over(to, player: @leader) = Game::Squads::HandOverSquadLeadership.new.call(player:, successor_token: to.token)

  test "the leader hands the role to another member" do
    assert hand_over(@world.public_members.second).success?
    assert_equal @world.public_members.second.id, @world.public_squad.reload.leader_id
  end

  test "the hand-over is published with the squad token and both players" do
    hand_over(@world.public_members.second).value!

    event = game_events(@leader, Game::SquadLeadershipHandedOver).sole
    assert_equal({ squad_token: @world.public_squad.token, player_ids: [ @leader.id, @world.public_members.second.id ] }, event.data)
  end

  test "the old leader can then leave, and a former leader cannot hand over again" do
    hand_over(@world.public_members.second).value!

    assert_equal :not_leader, hand_over(@world.public_members.third).failure
    assert Game::Squads::LeaveSquad.new.call(player: @leader).success?
  end

  test "a member who is not the leader is refused" do
    assert_equal :not_leader, hand_over(@world.public_members.third, player: @world.public_members.second).failure
    assert_equal @leader.id, @world.public_squad.reload.leader_id
  end

  test "the successor must be another member of the squad" do
    assert_equal :not_a_member, hand_over(@world.full_members.second).failure
    assert_equal :not_a_member, hand_over(@leader).failure
    assert_equal :not_a_member, Game::Squads::HandOverSquadLeadership.new.call(player: @leader, successor_token: "nope").failure
  end

  test "a player in no squad is refused" do
    assert_equal :not_in_squad, hand_over(@world.public_members.second, player: accounts_players(:player)).failure
  end

  test "a refusal publishes nothing" do
    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      hand_over(@world.full_members.second)
    end
  end
end
