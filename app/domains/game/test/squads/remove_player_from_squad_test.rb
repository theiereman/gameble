require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"

class Game::Squads::RemovePlayerFromSquadTest < ActiveSupport::TestCase
  include GamePacks
  include SquadFixtures

  setup { @world = build_squad_world }

  def remove(player) = Game::Squads::RemovePlayerFromSquad.new.call(player:)

  test "a member is taken out and the squad's players hear of it" do
    member = @world.public_members.second

    assert remove(member).success?
    event = game_events(member, Game::SquadLeft).sole
    assert_equal @world.public_squad.token, event.data[:squad_token]
    assert_equal false, event.data[:dissolved]
    assert_equal @world.public_members.map(&:id).sort, event.data[:player_ids].sort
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
    assert_equal true, game_events(@world.private_members.last, Game::SquadLeft).sole.data[:dissolved]
  end

  test "a player in no squad is a no-op" do
    assert remove(accounts_players(:player)).success?
  end

  test "the variant a handler calls changes the squad and publishes nothing" do
    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      Game::Squads::RemovePlayerFromSquad::Silent.new.call(player: @world.public_members.second).value!
    end
    assert_not Game::SquadMember.exists?(player_id: @world.public_members.second.id)
  end

  test "releasing a player takes them out of their squad" do
    member = @world.public_members.last

    Game::ReleasePlayer.new.call(player: member).value!

    assert_not Game::SquadMember.exists?(player_id: member.id)
  end

  test "releasing a leader hands the squad over and leaves no invitation, exclusion or notice of theirs" do
    leader = @world.private_members.first
    heir = @world.private_members.second
    outsider = accounts_players(:player)
    Game::Friendship.create!(low_player_id: [ leader.id, outsider.id ].min, high_player_id: [ leader.id, outsider.id ].max)
    Game::Squads::InviteToSquad.new.call(player: leader, invitee_token: outsider.token).value!
    Game::SquadExclusion.create!(squad: @world.public_squad, player_id: leader.id)
    Game::SquadNotice.write(leader.id, "removed", @world.public_squad.token)

    Game::ReleasePlayer.new.call(player: leader).value!

    assert_equal heir.id, @world.private_squad.reload.leader_id
    assert_not Game::SquadInvitation.exists?(inviter_id: leader.id)
    assert_not Game::SquadExclusion.exists?(player_id: leader.id)
    assert_not Game::SquadNotice.exists?(player_id: leader.id)
  end
end
