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

  test "leaving or being removed while the war runs sets left_at on the roster row and keeps the figures" do
    monday = Time.current.utc.beginning_of_week
    Game::Squads::StartRound.new.call(starts_at: monday).value!
    war = Game::Squads::PairWar.new.call(squad_a: @world.public_squad, squad_b: @world.full_squad, starts_at: monday).value!
    leaver = @world.public_members.second
    removed = @world.public_members.third
    open_capsules!(leaver, 1, on: monday + 1.minute)

    assert leave(leaver).success?
    Game::Squads::RemoveFromSquad.new.call(player: @world.public_members.first, member_token: removed.token).value!

    rows = Game::SquadWarMember.where(player_id: [ leaver.id, removed.id ])
    assert_equal 2, rows.count
    assert rows.all? { it.left_at.present? }
    assert_nil Game::SquadWarMember.find_by!(player_id: @world.public_members.first.id).left_at
    assert_not Game::Squads::WarSeat.holds?(leaver)
    figures = Game::Squads::WarFigures.for(Game::SquadWar.last).flat_map(&:members).find { it.player_id == leaver.id }
    assert_equal 1, figures.capsules
  end

  test "a departure after the war's end leaves the roster row alone" do
    monday = Time.current.utc.beginning_of_week - 14.days
    Game::SquadWarRound.create!(starts_at: monday)
    war = Game::SquadWar.create!(starts_at: monday, ends_at: monday + 7.days, status: "settled")
    side = Game::SquadWarSide.create!(war:, starts_at: monday, squad: @world.public_squad)
    member = @world.public_members.second
    Game::SquadWarMember.create!(side:, starts_at: monday, player_id: member.id)

    leave(member).value!

    assert_nil Game::SquadWarMember.find_by!(player_id: member.id).left_at
  end
end
