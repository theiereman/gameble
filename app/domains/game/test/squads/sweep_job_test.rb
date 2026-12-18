require "test_helper"
require "support/singleton_stub"
require "support/game_packs"
require "support/squad_fixtures"

class Game::Squads::SweepJobTest < ActiveSupport::TestCase
  include GamePacks
  include SquadFixtures
  include SingletonStub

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

  test "old notices and closed invitations are purged, recent and open ones stay" do
    squad = @world.public_squad
    leader = @world.public_members.first
    invitee = accounts_players(:player)
    old = 91.days.ago
    Game::SquadNotice.write(invitee.id, "removed", "old")
    Game::SquadNotice.write(invitee.id, "removed", "recent")
    Game::SquadNotice.where(subject_token: "old").update_all(created_at: old)
    invite = ->(status, at) { Game::SquadInvitation.create!(squad:, inviter_id: leader.id, invitee_id: invitee.id, status:, expires_at: 1.day.from_now, updated_at: at) }
    closed = %w[accepted ignored expired void].map { invite.call(it, old) }
    recent = invite.call("ignored", 1.day.ago)
    open_one = invite.call("pending", old)

    sweep

    assert_equal %w[recent], Game::SquadNotice.where(player_id: invitee.id).pluck(:subject_token)
    assert_equal [ recent.id, open_one.id ].sort, Game::SquadInvitation.where(id: closed.map(&:id) + [ recent.id, open_one.id ]).pluck(:id).sort
  end

  test "one member failing to reconcile does not stop the sweep" do
    @world.public_members.values_at(1, 2).each { it.update!(visibility: :private) }
    ids = Game::Squads::ReconcileMembers.evictable.order(:id).pluck(:id)
    failing = ids.first
    real = Game::Squads::ReconcileMembers.new
    flaky = Object.new
    flaky.define_singleton_method(:call) { |player:| player.id == failing ? raise("boom") : real.call(player:) }
    reports = []

    stub_singleton(Game::Squads::ReconcileMembers, :new, -> { flaky }) do
      stub_singleton(Rails.error, :report, ->(error, **) { reports << error.message }) { sweep }
    end

    assert_equal [ "boom" ], reports
    assert Game::SquadMember.exists?(player_id: failing)
    assert_not Game::SquadMember.exists?(player_id: ids.last)
  end
end
