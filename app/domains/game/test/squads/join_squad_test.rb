require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"

class Game::Squads::JoinSquadTest < ActiveSupport::TestCase
  include GamePacks
  include SquadFixtures

  setup do
    @player = accounts_players(:player)
    @world = build_squad_world
  end

  def join(squad, player: @player) = Game::Squads::JoinSquad.new.call(player:, squad_token: squad.token)

  test "a free seat in a public squad is taken in one call" do
    squad = @world.public_squad

    assert join(squad).success?
    assert_equal 5, Game::SquadMember.where(squad_id: squad.id).count
    assert Game::Connections.connected?(@player, @world.public_members.second)
    assert_in_delta Time.current, Game::PlayerState.find_by!(player_id: @player.id).squad_changed_at, 5
  end

  test "joining is published with the squad token and the members it concerns" do
    squad = @world.public_squad
    join(squad).value!

    event = game_events(@player, Game::SquadJoined).sole
    assert_equal squad.token, event.data[:squad_token]
    assert_includes event.data[:player_ids], @player.id
    assert_equal 5, event.data[:player_ids].size
  end

  test "a full squad refuses" do
    assert_equal :squad_full, join(@world.full_squad).failure
  end

  test "a private squad refuses a join" do
    assert_equal :squad_private, join(@world.private_squad).failure
  end

  test "a dissolved squad refuses" do
    assert_equal :squad_dissolved, join(@world.dissolved_squad).failure
  end

  test "an unknown token is refused" do
    assert_equal :squad_not_found, Game::Squads::JoinSquad.new.call(player: @player, squad_token: "nope").failure
  end

  test "a member of a squad cannot join another" do
    assert_equal :already_in_squad, join(@world.public_squad, player: @world.full_members.second).failure
  end

  test "a private-profile player cannot join" do
    assert_equal :profile_private, join(@world.public_squad, player: @world.private_profile).failure
  end

  test "a banned player cannot join" do
    assert_equal :player_required, join(@world.public_squad, player: @world.banned).failure
  end

  test "a player who changed squad within the hour is refused, then allowed after it" do
    join(@world.public_squad).value!
    Game::Squads::LeaveSquad.new.call(player: @player).value!

    assert_equal :squad_cooldown, join(@world.public_squad).failure
    travel_to(Game::Squads::SQUAD_CHANGE_COOLDOWN.from_now + 1.minute) { assert join(@world.public_squad).success? }
  end

  test "a refusal writes nothing" do
    assert_no_difference [ -> { Game::SquadMember.count }, -> { Rails.configuration.event_store.read.count } ] do
      join(@world.full_squad)
      join(@world.private_squad)
    end
  end

  test "the sixth player cannot take a seat in a squad of five" do
    squad = @world.public_squad
    join(squad).value!

    assert_equal :squad_full, join(squad, player: accounts_players(:moderator)).failure
    assert_equal 5, Game::SquadMember.where(squad_id: squad.id).count
  end
end
