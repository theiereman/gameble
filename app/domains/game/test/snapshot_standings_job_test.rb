require "test_helper"
require_relative "../../../../test/support/rake_tasks"

class Game::SnapshotStandingsJobTest < ActiveSupport::TestCase
  include RakeTasks
  setup do
    Game::ServiceStanding.insert_all!(Game::Services::KEYS.map { { player_id: accounts_players(:player).id, service: it, figure: 1, percentile: 50 } })
  end

  test "the standings are stored under the Monday of the week the job runs" do
    Game::SnapshotStandingsJob.perform_now(now: Time.utc(2026, 12, 2, 2))

    assert_equal [ Date.new(2026, 11, 30) ], Game::ServiceSnapshot.distinct.pluck(:week_start)
    assert_equal 5, Game::ServiceSnapshot.count
  end

  test "a second run the same week leaves one row per member and service" do
    2.times { Game::SnapshotStandingsJob.perform_now(now: Time.utc(2026, 12, 1, 2)) }

    assert_equal 5, Game::ServiceSnapshot.count
  end

  def run_first_run_task = capture_io { rake_task("game:snapshot_standings_first_run").execute }.first

  test "the first deploy's task snapshots this week once, and leaves a snapshotted week to the Monday run" do
    travel_to(Time.utc(2026, 12, 2, 15)) do
      first = run_first_run_task
      Game::ServiceStanding.update_all(figure: 9)
      again = run_first_run_task

      assert_match(/the week of 2026-11-30 snapshotted/, first)
      assert_match(/already snapshotted/, again)
      assert_equal [ 1 ], Game::ServiceSnapshot.distinct.pluck(:figure)
    end
  end

  test "the first deploy's task snapshots nothing before the first grading wrote standings" do
    Game::ServiceStanding.delete_all

    assert_match(/no standings yet/, run_first_run_task)
    assert_empty Game::ServiceSnapshot.all
  end
end
