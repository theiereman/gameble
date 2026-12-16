require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"

class Game::Squads::RemovePlayerFromSquadTest < ActiveSupport::TestCase
  include GamePacks
  include SquadFixtures

  setup { @world = build_squad_world }

  def remove(player) = Game::Squads::RemovePlayerFromSquad.new.call(player:)

  test "a member is taken out and publishes nothing" do
    member = @world.public_members.second

    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      assert remove(member).success?
    end
    assert_not Game::SquadMember.exists?(player_id: member.id)
    assert_equal @world.public_members.first.id, @world.public_squad.reload.leader_id
  end

  test "a leader's seat goes to the member who joined first, then the lowest id" do
    heir = @world.public_members.third
    Game::SquadMember.where(player_id: heir.id).update_all(joined_at: 10.days.ago)

    remove(@world.public_members.first).value!

    assert_equal heir.id, @world.public_squad.reload.leader_id
  end

  test "the last member leaving dissolves the squad" do
    @world.private_members.each { remove(it).value! }

    assert @world.private_squad.reload.dissolved?
  end

  test "a player in no squad is a no-op" do
    assert remove(accounts_players(:player)).success?
  end

  test "releasing a player takes them out of their squad" do
    member = @world.public_members.last

    Game::ReleasePlayer.new.call(player: member).value!

    assert_not Game::SquadMember.exists?(player_id: member.id)
  end
end
