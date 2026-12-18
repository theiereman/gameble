require "test_helper"
require "support/game_packs"
require_relative "../support/squad_wars"

class Game::Squads::SettleWarTest < ActiveSupport::TestCase
  include GamePacks
  include SquadWars

  setup do
    build_war
    @after_grace = @monday + 7.days + Game::Squads::SETTLEMENT_GRACE
  end

  def settle(now: @after_grace) = Game::Squads::SettleWar.new.call(war: @war, now:)

  def verdict_of(ours, theirs)
    figures = [ [ @our_side, ours ], [ @their_side, theirs ] ].map do |side, (duels, capsules, sales)|
      Game::Squads::WarFigures::SideFigures.new(side:, members: [ Game::Squads::WarFigures::MemberFigures.new(player_id: 0, duels:, capsules:, sales:) ])
    end
    Game::Squads::WarVerdict.of(figures)
  end

  test "most fronts wins the war and the figures of both sides are stored" do
    2.times { finish_war_duel(@ours.first, @theirs.first) }
    open_capsules!(@ours.last, 3, on: @monday + 1.day)
    open_capsules!(@theirs.first, 1, on: @monday + 1.day)

    settle.value!

    @war.reload
    assert_equal [ "settled", @our_side.id, "fronts" ], [ @war.status, @war.winner_side_id, @war.decided_by ]
    assert_not_nil @war.settled_at
    assert_equal [ 2, 3, 0, 2 ], @our_side.reload.then { [ it.duels, it.capsules, it.sales, it.fronts_won ] }
    assert_equal [ 0, 1, 0, 0 ], @their_side.reload.then { [ it.duels, it.capsules, it.sales, it.fronts_won ] }
  end

  test "a war level on fronts goes to the side with more capsules" do
    finish_war_duel(@ours.first, @theirs.first)
    open_capsules!(@theirs.first, 2, on: @monday + 1.day)

    settle.value!

    assert_equal [ @their_side.id, "capsules", 1, 1 ], [ @war.reload.winner_side_id, @war.decided_by, @our_side.reload.fronts_won, @their_side.reload.fronts_won ]
  end

  test "capsules then sales revenue then the older squad break a tie" do
    assert_equal [ :sales, @their_side ], verdict_of([ 1, 2, 5 ], [ 0, 2, 9 ]).then { [ it.decided_by, it.winner.side ] }
    assert_equal [ :capsules, @their_side ], verdict_of([ 1, 2, 0 ], [ 0, 3, 0 ]).then { [ it.decided_by, it.winner.side ] }
    assert_equal [ :fronts, @their_side ], verdict_of([ 0, 0, 1 ], [ 0, 0, 2 ]).then { [ it.decided_by, it.winner.side ] }

    @their_side.squad.update!(created_at: 1.year.ago)
    level = verdict_of([ 1, 1, 1 ], [ 1, 1, 1 ])
    assert_equal [ :age, @their_side ], [ level.decided_by, level.winner.side ]
    @their_side.squad.update!(created_at: @our_side.squad.created_at)
    same_age = verdict_of([ 0, 0, 0 ], [ 0, 0, 0 ])
    assert_equal [ :age, @our_side.squad_id ], [ same_age.decided_by, same_age.winner.side.squad_id ]
  end

  test "a rerun settles nothing again and publishes nothing" do
    settle.value!
    settled_at = @war.reload.settled_at

    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      settle(now: @after_grace + 1.hour).value!
    end
    assert_equal settled_at, @war.reload.settled_at
  end

  test "a war is not settled before its end and the grace" do
    assert_equal :war_not_ended, settle(now: @after_grace - 1.second).failure
    assert_equal "running", @war.reload.status
  end

  test "a duel ending by absence after the end counts for nobody" do
    finish_war_duel(@ours.first, @theirs.first, at: @monday + 7.days + 2.minutes, ending: "absence")

    settle.value!

    assert_equal [ 0, 0 ], [ @our_side, @their_side ].map { it.reload.duels }
  end

  test "each roster member, a leaver included, hears the result once and the squad page counts the win" do
    open_capsules!(@ours.first, 1, on: @monday + 1.day)
    Game::SquadWarMember.where(player_id: @ours.last.id).update_all(left_at: @monday + 2.days)

    settle.value!
    settle(now: @after_grace + 1.hour).value!

    heard = Game::SquadNotice.where(kind: "war_result", subject_token: @war.token).pluck(:player_id)
    assert_equal (@ours + @theirs).map(&:id).sort, heard.sort
    assert_equal [ 1, 0 ], [ @our_side.squad, @their_side.squad ].map { Game::Squads::WarWins.of(it) }
  end

  test "the result line names the opponent, the fronts and the capsule only for a winner still on the roster" do
    2.times { finish_war_duel(@ours.first, @theirs.first) }
    Game::SquadWarMember.where(player_id: @ours.last.id).update_all(left_at: @monday + 2.days)
    settle.value!
    now = @after_grace

    line = ->(player) { Game::BellItems.call(player, now:).squads.sole }

    won = line.call(@ours.first).result
    assert_equal [ true, 1, 0, "fronts", true ], [ won.won, won.ours, won.theirs, won.decided_by, won.capsule ]
    assert_equal [ :war_result, @their_side.squad.name ], [ line.call(@ours.first).kind, line.call(@ours.first).squad_name ]
    assert_not line.call(@ours.last).result.capsule
    lost = line.call(@theirs.first).result
    assert_equal [ false, 0, 1, false ], [ lost.won, lost.ours, lost.theirs, lost.capsule ]
    assert_empty Game::BellItems.call(@ours.first, now: now + 8.days).squads
  end

  test "the hourly job settles a war once past its grace and leaves a running one alone" do
    Game::Squads::WeeklyWarsJob.perform_now(now: @after_grace - 1.minute)
    assert_equal "running", @war.reload.status

    Game::Squads::WeeklyWarsJob.perform_now(now: @after_grace)

    assert_equal "settled", @war.reload.status
  end

  test "a member who leaves after the war ended but before its settlement is off the roster and loses the capsule" do
    travel_to @monday + 7.days + 1.minute

    Game::Squads::LeaveSquad.new.call(player: @ours.last).value!

    assert_not_nil Game::SquadWarMember.find_by!(player_id: @ours.last.id).left_at
    assert_not Game::Squads::WarSeat.holds?(@ours.last)
  end

  test "one war that cannot settle is reported and does not stop the next one" do
    second = another_war(@monday - 7.days)
    squads = 2.times.map do |index|
      members = Array.new(2) { squad_player(2 + index, 0) }
      squad = found_squad("Autre #{index}", members, "public")
      side = Game::SquadWarSide.create!(war: second, starts_at: second.starts_at, squad:)
      members.each { Game::SquadWarMember.create!(side:, starts_at: second.starts_at, player_id: it.id) }
      squad
    end
    reported = []
    subscriber = Object.new
    subscriber.define_singleton_method(:report) { |error, **| reported << error.message }
    Rails.error.subscribe(subscriber)
    real = Game::Squads::SettleWar.new
    failing = Object.new
    first_id = @war.id
    failing.define_singleton_method(:call) { |war:, now:| war.id == first_id ? raise("boom") : real.call(war:, now:) }
    original = Game::Squads::SettleWar.method(:new)
    Game::Squads::SettleWar.define_singleton_method(:new) { |*| failing }
    begin
      Game::Squads::WeeklyWarsJob.perform_now(now: @after_grace)
    ensure
      Game::Squads::SettleWar.define_singleton_method(:new, original)
      Rails.error.unsubscribe(subscriber)
    end

    assert_equal [ "running", "settled" ], [ @war, second ].map { it.reload.status }
    assert_equal [ "boom" ], reported
    assert_equal 2, squads.size
  end
end
