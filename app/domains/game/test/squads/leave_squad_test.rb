require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"

class Game::Squads::LeaveSquadTest < ActiveSupport::TestCase
  include GamePacks
  include SquadFixtures

  setup { @world = build_squad_world }

  def leave(player) = Game::Squads::LeaveSquad.new.call(player:)

  test "a member leaves at once and stops being a squadmate" do
    member = @world.public_members.second
    squad = @world.public_squad

    assert leave(member).success?
    assert_not Game::SquadMember.exists?(player_id: member.id)
    assert_not squad.reload.dissolved?
    assert_not Game::Connections.connected?(member, @world.public_members.third)
    assert_in_delta Time.current, Game::PlayerState.find_by!(player_id: member.id).squad_changed_at, 5
  end

  test "leaving is published with the squad token and the concerned players" do
    leave(@world.public_members.second).value!

    event = game_events(@world.public_members.second, Game::SquadLeft).sole
    assert_equal @world.public_squad.token, event.data[:squad_token]
    assert_includes event.data[:player_ids], @world.public_members.second.id
    assert_equal false, event.data[:dissolved]
  end

  test "a leader with other members must hand over first" do
    assert_equal :leader_must_hand_over, leave(@world.public_members.first).failure
    assert Game::SquadMember.exists?(player_id: @world.public_members.first.id)
  end

  test "the last member leaving dissolves the squad" do
    founder = accounts_players(:player)
    squad = Game::Squads::CreateSquad.new.call(player: founder, name: "Solitaire").value!

    assert leave(founder).success?
    assert squad.reload.dissolved?
    assert_equal true, game_events(founder, Game::SquadLeft).sole.data[:dissolved]
  end

  test "a player in no squad cannot leave" do
    assert_equal :not_in_squad, leave(accounts_players(:player)).failure
  end

  test "a banned member can still leave" do
    member = @world.public_members.second
    member.update!(banned_at: Time.current)

    assert leave(member).success?
  end
end
