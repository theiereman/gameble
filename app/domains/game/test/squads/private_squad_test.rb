require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"
require "support/holdings"

class Game::Squads::PrivateSquadTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GamePacks
  include SquadFixtures
  include Holdings

  setup do
    @world = build_squad_world
    @leader = @world.private_members.first
    @outsider = accounts_players(:player)
    befriend(@leader, @outsider)
  end

  def befriend(first, second) = Game::Friendship.create!(low_player_id: [ first.id, second.id ].min, high_player_id: [ first.id, second.id ].max)
  def invite(invitee = @outsider, leader: @leader) = Game::Squads::InviteToSquad.new.call(player: leader, invitee_token: invitee.token)
  def answer(invitation, answer, player: @outsider) = Game::Squads::AnswerSquadInvitation.new.call(player:, invitation_token: invitation.token, answer:)
  def join(squad, player: @outsider) = Game::Squads::JoinSquad.new.call(player:, squad_token: squad.token)
  def remove(member, leader: @leader) = Game::Squads::RemoveFromSquad.new.call(player: leader, member_token: member.token)
  def member?(player) = Game::SquadMember.exists?(player_id: player.id)

  test "a private squad refuses a join, and an invited friend joins" do
    assert_equal :squad_private, join(@world.private_squad).failure

    invitation = invite.value!
    assert_equal "pending", invitation.status
    assert_in_delta 7.days.from_now, invitation.expires_at, 5
    assert answer(invitation, "accept").success?

    assert member?(@outsider)
    assert_equal "accepted", invitation.reload.status
    assert Game::Connections.connected?(@outsider, @leader)
  end

  test "an invitation writes its notice and publishes once" do
    invitation = invite.value!

    assert Game::SquadNotice.exists?(player_id: @outsider.id, kind: "invitation", subject_token: invitation.token)
    event = game_events(@leader, Game::SquadInvitationSent).sole
    assert_equal [ @world.private_squad.token, invitation.token ], [ event.data[:squad_token], event.data[:invitation_token] ]
  end

  test "only the leader invites, and only a friend by a real friendship row" do
    stranger = accounts_players(:moderator)

    assert_equal :not_a_friend, invite(stranger).failure
    mate = @world.private_members.last
    befriend(mate, @outsider)
    assert_equal :not_leader, invite(@outsider, leader: mate).failure
    assert_equal :not_in_squad, invite(@leader, leader: @outsider).failure
    assert_equal :not_a_friend, Game::Squads::InviteToSquad.new.call(player: @leader, invitee_token: "nope").failure
  end

  test "an invitee in a squad, with a private profile, or already invited is refused" do
    member = @world.public_members.first
    befriend(@leader, member)
    assert_equal :invitee_in_squad, invite(member).failure

    @outsider.update!(visibility: :private)
    assert_equal :profile_private, invite.failure

    @outsider.update!(visibility: :public)
    invite.value!
    assert_equal :already_invited, invite.failure

    Game::SquadInvitation.where(invitee_id: @outsider.id).update_all(status: "ignored")
    assert_equal :already_invited, invite.failure

    Game::SquadInvitation.where(invitee_id: @outsider.id).update_all(expires_at: 1.minute.ago)
    assert invite.success?
  end

  test "a full squad cannot invite and 10 pending invitations are the limit" do
    full_leader = @world.full_members.first
    befriend(full_leader, @outsider)
    assert_equal :squad_full, invite(@outsider, leader: full_leader).failure

    10.times do |index|
      other = create_player(steam_id: "7656119796051#{index.to_s.rjust(4, "0")}", persona_name: "Friend #{index}")
      befriend(@leader, other)
      Game::SquadInvitation.create!(squad: @world.private_squad, inviter_id: @leader.id, invitee_id: other.id, expires_at: 1.day.from_now)
    end
    assert_equal :too_many_invitations, invite.failure
  end

  test "ignoring an invitation keeps the player out" do
    invitation = invite.value!

    assert answer(invitation, "ignore").success?
    assert_equal "ignored", invitation.reload.status
    assert_not member?(@outsider)
    assert_equal :invitation_closed, answer(invitation, "accept").failure
  end

  test "an invitation is answered by its invitee only, and an unknown answer is refused" do
    invitation = invite.value!

    assert_equal :invitation_not_found, answer(invitation, "accept", player: accounts_players(:moderator)).failure
    assert_equal :invalid_answer, answer(invitation, "maybe").failure
  end

  test "an expired invitation is refused and the sweep sets it expired" do
    invitation = invite.value!
    invitation.update!(expires_at: 1.minute.ago)

    assert_equal :invitation_closed, answer(invitation, "accept").failure
    Game::Squads::SweepJob.perform_now
    assert_equal "expired", invitation.reload.status
  end

  test "a pending invitation turns void when the squad fills" do
    leader = @world.public_members.first
    befriend(leader, @outsider)
    invitation = invite(leader:).value!

    assert join(@world.public_squad, player: accounts_players(:moderator)).success?

    assert_equal "void", invitation.reload.status
    assert_equal :invitation_closed, answer(invitation, "accept").failure
  end

  test "an invitation turns void when the invitee joins another squad" do
    invitation = invite.value!

    assert join(@world.public_squad).success?

    assert_equal "void", invitation.reload.status
  end

  test "the invitations of a dissolved squad turn void" do
    invitation = invite.value!
    @world.private_members.last.then { Game::Squads::LeaveSquad.new.call(player: it).value! }

    Game::Squads::LeaveSquad.new.call(player: @leader).value!

    assert_equal "void", invitation.reload.status
  end

  test "the leader removes a member, who cannot return until a new invitation" do
    squad = @world.public_squad
    leader = @world.public_members.first
    member = @world.public_members.second

    assert remove(member, leader:).success?

    assert_not member?(member)
    assert Game::SquadExclusion.exists?(squad_id: squad.id, player_id: member.id)
    assert Game::SquadNotice.exists?(player_id: member.id, kind: "removed", subject_token: squad.token)
    assert_not Game::Connections.connected?(member, @world.public_members.third)
    assert_equal :removed_from_squad, join(squad, player: member).failure
    assert_equal squad.token, game_events(leader, Game::SquadMemberRemoved).sole.data[:squad_token]

    befriend(leader, member)
    invitation = invite(member, leader:).value!
    assert_not Game::SquadExclusion.exists?(squad_id: squad.id, player_id: member.id)
    assert answer(invitation, "accept", player: member).success?
  end

  test "a removal is the leader's alone, of a member only, and not of oneself" do
    leader = @world.public_members.first

    assert_equal :not_leader, remove(@world.public_members.third, leader: @world.public_members.second).failure
    assert_equal :not_a_member, remove(@world.full_members.second, leader:).failure
    assert_equal :not_a_member, remove(leader, leader:).failure
    assert_equal :not_in_squad, remove(leader, leader: @outsider).failure
  end

  test "a removal cancels the trades only the squad allowed and frees the copies" do
    leader = @world.public_members.first
    member = @world.public_members.second
    mine = catalog_card_seasons(:portal_one).id
    theirs = catalog_card_seasons(:rare_card_one).id
    hold(member, mine, 2)
    hold(leader, theirs, 2)
    trade = Game::ProposeTrade.new.call(player: member, recipient: leader, offer: { mine => 1 }, request: { theirs => 1 }).value!

    remove(member, leader:).value!

    assert_equal "cancelled", trade.reload.status
    assert_equal 0, holding_of(member, mine).reserved
  end

  test "the visibility is set by the leader to a known value" do
    squad = @world.public_squad
    set = ->(player, visibility) { Game::Squads::SetSquadVisibility.new.call(player:, visibility:) }

    assert set.call(@world.public_members.first, "private").success?
    assert_equal "private", squad.reload.visibility
    assert_equal :not_leader, set.call(@world.public_members.second, "public").failure
    assert_equal :invalid_squad_visibility, set.call(@world.public_members.first, "secret").failure
    assert_equal :not_in_squad, set.call(@outsider, "public").failure
    assert_equal "private", game_events(@world.public_members.first, Game::SquadVisibilityChanged).sole.data[:visibility]
  end

  test "a failure writes nothing" do
    assert_no_difference [ -> { Game::SquadInvitation.count }, -> { Game::SquadNotice.count }, -> { Rails.configuration.event_store.read.count } ] do
      invite(accounts_players(:moderator))
      remove(@leader, leader: @leader)
    end
  end

  test "releasing a player deletes their invitations, exclusions and notices" do
    invitation = invite.value!
    Game::SquadExclusion.create!(squad: @world.private_squad, player_id: @outsider.id, created_at: Time.current)

    Game::ReleasePlayer.new.call(player: @outsider).value!

    assert_not Game::SquadInvitation.exists?(id: invitation.id)
    assert_not Game::SquadExclusion.exists?(player_id: @outsider.id)
    assert_not Game::SquadNotice.exists?(player_id: @outsider.id)
  end
end
