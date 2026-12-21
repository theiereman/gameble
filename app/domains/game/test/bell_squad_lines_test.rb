require "test_helper"
require "support/squad_fixtures"

# The bell's squad lines: an invitation while it is open, a removal for a week, the leader's name while it is hidden.
class Game::BellSquadLinesTest < ActiveSupport::TestCase
  include SquadFixtures

  setup do
    @world = build_squad_world
    @leader = @world.private_members.first
    @player = accounts_players(:player)
    Game::Friendship.create!(low_player_id: [ @leader.id, @player.id ].min, high_player_id: [ @leader.id, @player.id ].max)
  end

  def lines(player = @player, now: Time.current) = Game::BellItems.call(player, now:).squads
  def invite = Game::Squads::InviteToSquad.new.call(player: @leader, invitee_token: @player.token).value!

  test "an open invitation is one line naming the squad and who invites, and it goes once answered" do
    invitation = invite

    line = lines.sole
    assert_equal [ :invitation, invitation.token, @world.private_squad.token, "Cercle Secret", @leader ], [ line.kind, line.token, line.squad_token, line.squad_name, line.inviter ]

    Game::Squads::AnswerSquadInvitation.new.call(player: @player, invitation_token: invitation.token, answer: "ignore").value!
    assert_empty lines
  end

  test "an invitation past its date is no line" do
    invite

    assert_empty lines(now: 8.days.from_now)
  end

  test "a removal is one line for a week" do
    leader = @world.public_members.first
    member = @world.public_members.second
    Game::Squads::RemoveFromSquad.new.call(player: leader, member_token: member.token).value!

    assert_equal [ :removed, "Les Veilleurs" ], lines(member).map { [ it.kind, it.squad_name ] }.sole
    assert_empty lines(member, now: 8.days.from_now)
    assert_empty lines(leader)
  end

  test "a hidden name is a line for the leader alone, while the name stays hidden" do
    squad = @world.public_squad
    leader = @world.public_members.first
    Game::SquadNotice.write(leader.id, "name_hidden", squad.token)
    Game::SquadNotice.write(@world.public_members.second.id, "name_hidden", squad.token)
    assert_empty lines(leader)

    squad.update!(name_review: "flagged")

    assert_equal [ :name_hidden ], lines(leader).map(&:kind)
    assert_empty lines(@world.public_members.second)
  end
end
