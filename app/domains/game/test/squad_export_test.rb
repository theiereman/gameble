require "test_helper"
require "support/squad_fixtures"

class Game::SquadExportTest < ActiveSupport::TestCase
  include SquadFixtures

  setup do
    @world = build_squad_world
    @leader = @world.private_members.first
    @player = accounts_players(:player)
    Game::Friendship.create!(low_player_id: [ @leader.id, @player.id ].min, high_player_id: [ @leader.id, @player.id ].max)
  end

  def export(player) = Game::ExportOf.call(player)

  test "a player in no squad has no squad and no squad invitation" do
    result = export(@player)

    assert_nil result.squad
    assert_empty result.squad_invitations
  end

  test "a member's export names the squad, the role, the crest and the join date" do
    member = @world.public_members.second
    leader = export(@world.public_members.first).squad

    squad = export(member).squad

    assert_equal [ "Les Veilleurs", "member", "public" ], [ squad.name, squad.role, squad.visibility ]
    assert_equal "leader", leader.role
    assert_equal @world.public_squad.crest_shape, squad.crest[:crest_shape]
    assert_in_delta 8.days.ago, squad.joined_at, 1.minute
  end

  test "a dissolved squad is no longer the player's squad" do
    @world.public_squad.update!(dissolved_at: Time.current)

    assert_nil export(@world.public_members.first).squad
  end

  test "invitations list both directions with the squad's name, never the other player" do
    Game::Squads::InviteToSquad.new.call(player: @leader, invitee_token: @player.token).value!

    received = export(@player).squad_invitations.sole
    sent = export(@leader).squad_invitations.sole

    assert_equal [ "received", "Cercle Secret", "pending" ], [ received.direction, received.squad_name, received.status ]
    assert_equal "sent", sent.direction
    assert_equal %i[direction squad_name status sent_at expires_at], received.to_h.keys
  end
end
