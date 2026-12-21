require "test_helper"
require "support/squad_fixtures"

class Game::Squads::SquadInvitationQueriesTest < ActiveSupport::TestCase
  include SquadFixtures

  setup do
    @world = build_squad_world
    @squad = @world.public_squad
    @leader = @world.public_members.first
    @free = accounts_players(:player)
  end

  def befriend(other) = Game::Friendship.create!(low_player_id: [ @leader.id, other.id ].min, high_player_id: [ @leader.id, other.id ].max)
  def invite(invitee) = Game::Squads::InviteToSquad.new.call(player: @leader, invitee_token: invitee.token).value!
  def invitable = Game::Squads::InvitableFriends.for(@squad, @leader)

  test "the leader's friends in no squad with a profile open to friends are invitable, a squadmate, a member elsewhere, a private profile and a stranger are not" do
    [ @free, @world.full_members.first, @world.private_profile ].each { befriend(it) }

    assert_equal [ @free ], invitable.map(&:player)
    assert_not invitable.sole.invited?
  end

  test "an invited friend stays listed as invited, an ignored invitation too, until it lapses" do
    befriend(@free)
    invitation = invite(@free)
    assert invitable.sole.invited?

    Game::Squads::AnswerSquadInvitation.new.call(player: @free, invitation_token: invitation.token, answer: "ignore").value!
    assert invitable.sole.invited?

    travel_to(Game::Squads::INVITATION_LIFETIME.from_now + 1.minute) { assert_not invitable.sole.invited? }
  end

  test "an invitee finds the invitation they can still answer, and nothing once it is answered or lapsed" do
    befriend(@free)
    invitation = invite(@free)

    assert_equal invitation, Game::Squads::PendingInvitation.for(@squad, @free)
    assert_nil Game::Squads::PendingInvitation.for(@world.full_squad, @free)
    assert_nil Game::Squads::PendingInvitation.for(@squad, nil)
    travel_to(Game::Squads::INVITATION_LIFETIME.from_now + 1.minute) { assert_nil Game::Squads::PendingInvitation.for(@squad, @free) }
    Game::Squads::AnswerSquadInvitation.new.call(player: @free, invitation_token: invitation.token, answer: "ignore").value!
    assert_nil Game::Squads::PendingInvitation.for(@squad, @free)
  end

  test "a member is found by token among their squad's members only" do
    assert_equal @world.public_members.second, Game::Squads::MembersOf.find(@squad, @world.public_members.second.token).player
    assert_nil Game::Squads::MembersOf.find(@squad, @world.full_members.first.token)
    assert_nil Game::Squads::MembersOf.find(@squad, nil)
  end
end
