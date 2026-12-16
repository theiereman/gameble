require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"

class Game::Squads::SweepJobTest < ActiveSupport::TestCase
  include GamePacks
  include SquadFixtures

  setup { @world = build_squad_world }

  def sweep = Game::Squads::SweepJob.perform_now
  def member?(player) = Game::SquadMember.exists?(player_id: player.id)

  test "a member who went private meanwhile is evicted and the others stay" do
    private_member = @world.public_members.second
    private_member.update!(visibility: :private)

    sweep

    assert_not member?(private_member)
    assert member?(@world.public_members.third)
  end

  test "a banned or deleted member is evicted, and the leader's seat passes on" do
    @world.public_members.first.update!(banned_at: Time.current)
    @world.public_members.second.update_columns(deleted_at: Time.current, steam_id: nil)

    sweep

    assert_equal [ @world.public_members.third.id, @world.public_members.fourth.id ], Game::SquadMember.where(squad_id: @world.public_squad.id).order(:player_id).pluck(:player_id)
    assert_equal @world.public_members.third.id, @world.public_squad.reload.leader_id
  end

  test "a squad emptied by the sweep dissolves" do
    @world.private_members.each { it.update!(banned_at: Time.current) }

    sweep

    assert @world.private_squad.reload.dissolved?
  end

  test "a clean squad is untouched and the sweep publishes nothing" do
    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      sweep
    end
    assert_equal 4, Game::SquadMember.where(squad_id: @world.public_squad.id).count
  end

  test "going private through its event takes the player out of the squad" do
    member = @world.public_members.second
    member.update!(visibility: :private)

    Game::Handlers::VisibilityChanged.call(Struct.new(:data).new({ visibility: "private", player_id: member.id }))

    assert_not member?(member)
  end

  test "the sweep behind the drop task finds a banned squad member" do
    @world.public_members.second.update!(banned_at: Time.current)

    assert_includes Game::DropFriendsAndTradesJob.players_with_ties.pluck(:id), @world.public_members.second.id
  end
end
