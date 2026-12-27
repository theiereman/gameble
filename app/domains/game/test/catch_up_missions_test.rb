require "test_helper"
require "support/game_packs"
require_relative "support/mission_records"

# The finished missions of the day and the week just ended that no record holds, recorded in silence so their capsules wait.
class Game::CatchUpMissionsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GamePacks
  include MissionRecords

  attr_reader :day

  setup do
    @player = accounts_players(:player)
    @other = accounts_players(:moderator)
    @day = mission_day("capsules", days: 2)
    travel_to(after_the_day)
  end

  def after_the_day = @day.next_day.in_time_zone("UTC") + 5.minutes
  def finish_day(player = @player, on: @day) = open_capsules!(player, 20, on:)
  def catch_up = Game::Missions::CatchUpJob.perform_now
  def recorded(player = @player) = mission_completions(player).pluck(:mission, :period_start)
  def waiting(now: Time.current) = Game::Missions::Panel.call(@player, bank: Game::BankSummary.call(@player, now:), now:).waiting

  def queries(&)
    sql = []
    ActiveSupport::Notifications.subscribed(->(*, payload) { sql << payload[:sql] }, "sql.active_record", &)
    sql
  end

  # Runs `interfering` for each player, between the reading of their missions and the writing.
  def interfering_after_the_read(interfering)
    original = Game::Missions::Finished.method(:rows)
    Game::Missions::Finished.define_singleton_method(:rows) do |player, periods, at:|
      original.call(player, periods, at:).tap { interfering.call(player) }
    end
    yield
  ensure
    Game::Missions::Finished.define_singleton_method(:rows, original)
  end

  test "a finished day with no record leaves one, its capsule waiting until 14 days after the day's end" do
    finish_day

    catch_up

    assert_equal [ [ "capsules", @day ] ], recorded
    gone = @day.next_day.in_time_zone("UTC") + 14.days
    assert_equal [ 1, 1, 0 ], [ Time.current, gone - 1.second, gone ].map { waiting(now: it) }

    Game::Missions::CollectWaiting.new.call(player: @player).value!
    assert_equal [ "daily_mission" ], mission_packs(@player).map(&:kind)
  end

  test "a finished week with no record leaves one on its Monday, and its capsule waits" do
    monday = mission_week("weekly_capsules")
    open_capsules!(@player, 350, on: monday + 2)
    travel_to((monday + 7).in_time_zone("UTC") + 5.minutes)

    catch_up

    assert_equal [ [ "weekly_capsules", monday ] ], mission_completions(@player).where(mission: "weekly_capsules").pluck(:mission, :period_start)
    assert_equal 1, waiting
  end

  {
    "an unfinished mission" => ->(test) { test.open_capsules!(test.accounts_players(:player), 19, on: test.day) },
    "a mission finished in the day in progress" => ->(test) { test.finish_day(on: Time.current.utc.to_date) }
  }.each do |name, playing|
    test "#{name} leaves no record and takes no lock" do
      playing.call(self)

      sql = queries { catch_up }

      assert_equal 0, mission_completion_count(@player)
      assert_empty sql.grep(/pg_advisory_xact_lock/)
    end
  end

  test "the record is silent: no event and no job" do
    finish_day
    clear_enqueued_jobs

    catch_up

    assert_equal 1, mission_completion_count(@player)
    assert_empty game_events(@player)
    assert_empty enqueued_jobs
  end

  test "a second run keeps the one record and takes no lock" do
    finish_day
    catch_up
    first = mission_completions(@player).sole.attributes

    travel(1.hour)
    sql = queries { catch_up }

    assert_equal first, mission_completions(@player).sole.attributes
    assert_equal 1, waiting
    assert_empty sql.grep(/pg_advisory_xact_lock/)
  end

  test "a mission collected before the change keeps its one capsule" do
    travel_to(@day.in_time_zone("UTC") + 15.hours)
    finish_day
    Game::Missions::CollectCapsule.new.call(player: @player, mission: "capsules", period_start: @day).value!
    collected = mission_completions(@player).sole.attributes
    travel_to(after_the_day)

    catch_up

    assert_equal collected, mission_completions(@player).sole.attributes
    assert_equal [ 0, 1 ], [ waiting, mission_pack_count(@player) ]
  end

  {
    "a banned player" => ->(player) { player.update_columns(banned_at: Time.current) },
    "a deleted player" => ->(player) { player.update_columns(deleted_at: Time.current, steam_id: nil) }
  }.each do |name, leaving|
    test "#{name} gets no record" do
      finish_day
      leaving.call(@player)

      assert_no_error_reported { catch_up }

      assert_equal :player_required, Game::Missions::CatchUp.new.call(player: @player).failure
      assert_equal 0, mission_completion_count(@player)
    end
  end

  test "a player deleted between the read and the write gets no record, and nothing is reported" do
    finish_day
    deleting = ->(player) { player.class.where(id: player.id).update_all(deleted_at: Time.current, steam_id: nil) if player.id == @player.id }

    interfering_after_the_read(deleting) { assert_no_error_reported { catch_up } }

    assert_equal 0, mission_completion_count(@player)
  end

  test "a player whose recording raises is reported with their id, and the others are recorded" do
    finish_day
    finish_day(@other)
    raising = ->(player) { raise "the recording failed" if player.id == @player.id }

    report = nil
    interfering_after_the_read(raising) { report = assert_error_reported(RuntimeError) { catch_up } }

    assert_equal @player.id, report.context[:player_id]
    assert_equal [ [], [ [ "capsules", @day ] ] ], [ recorded, recorded(@other) ]
  end

  test "a database error outside a player's recording runs the job again" do
    finish_day
    original = Accounts::PlayersInBatches.method(:call)
    failures = [ ActiveRecord::ConnectionFailed ]
    Accounts::PlayersInBatches.define_singleton_method(:call) do |**options, &block|
      raise failures.pop, "lost" if failures.any?

      original.call(**options, &block)
    end

    perform_enqueued_jobs { Game::Missions::CatchUpJob.perform_later }

    assert_equal [ [ "capsules", @day ] ], recorded
  ensure
    Accounts::PlayersInBatches.define_singleton_method(:call, original)
  end
end
