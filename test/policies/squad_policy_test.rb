require "test_helper"
require "support/squad_fixtures"

class SquadPolicyTest < ActiveSupport::TestCase
  include SquadFixtures

  setup { @world = build_squad_world }

  def policy(player, squad = nil) = SquadPolicy.new(player, squad)

  test "a visitor may do nothing" do
    %i[create? join? leave? hand_over?].each { assert_not policy(nil, @world.public_squad).public_send(it) }
  end

  test "a free player may found and join a public squad, but not leave or hand over" do
    assert policy(accounts_players(:player)).create?
    assert policy(accounts_players(:player), @world.public_squad).join?
    assert_not policy(accounts_players(:player)).leave?
    assert_not policy(accounts_players(:player), @world.public_squad).hand_over?
  end

  test "joining is refused for a private, a dissolved squad and a banned player" do
    assert_not policy(accounts_players(:player), @world.private_squad).join?
    assert_not policy(accounts_players(:player), @world.dissolved_squad).join?
    assert_not policy(@world.banned, @world.public_squad).join?
    assert_not policy(@world.banned).create?
  end

  test "a member may leave but not found or join another squad" do
    member = @world.public_members.second

    assert policy(member).leave?
    assert_not policy(member).create?
    assert_not policy(member, @world.full_squad).join?
  end

  test "only the leader may hand over, and only in their own squad" do
    assert policy(@world.public_members.first, @world.public_squad).hand_over?
    assert_not policy(@world.public_members.second, @world.public_squad).hand_over?
    assert_not policy(@world.public_members.first, @world.full_squad).hand_over?
    assert_not policy(accounts_players(:administrator), @world.public_squad).hand_over?
  end

  test "any signed-in player may read the directory and a squad page, a visitor may not" do
    assert policy(accounts_players(:player)).index?
    assert policy(accounts_players(:player), @world.public_squad).show?
    assert_not policy(nil).index?
    assert_not policy(nil, @world.public_squad).show?
  end

  test "only a member opens the settings and a member's profile" do
    %i[settings? member_profile?].each do |action|
      assert policy(@world.public_members.second, @world.public_squad).public_send(action)
      assert_not policy(accounts_players(:player), @world.public_squad).public_send(action)
      assert_not policy(@world.public_members.second, @world.full_squad).public_send(action)
      assert_not policy(nil, @world.public_squad).public_send(action)
    end
  end

  test "only the leader of a live squad sets its visibility, its name and its crest, invites and removes" do
    leader, member = @world.public_members.first, @world.public_members.second

    %i[visibility? rename? crest? remove?].each do |action|
      assert policy(leader, @world.public_squad).public_send(action)
      assert_not policy(member, @world.public_squad).public_send(action)
      assert_not policy(accounts_players(:player), @world.public_squad).public_send(action)
      assert_not policy(leader, @world.full_squad).public_send(action)
      assert_not policy(nil, @world.public_squad).public_send(action)
    end
    assert policy(leader, @world.public_squad).invite?
    assert_not policy(member, @world.public_squad).invite?
    assert_not policy(@world.full_members.first, @world.full_squad).invite?
  end

  test "only the invitee answers an invitation, while it is pending" do
    invitee = accounts_players(:player)
    invitation = Struct.new(:invitee_id, :status).new(invitee.id, "pending")

    assert policy(invitee, invitation).answer_invitation?
    assert_not policy(@world.private_members.first, invitation).answer_invitation?
    assert_not policy(accounts_players(:moderator), invitation).answer_invitation?
    assert_not policy(nil, invitation).answer_invitation?
    invitation.status = "ignored"
    assert_not policy(invitee, invitation).answer_invitation?
  end
end
