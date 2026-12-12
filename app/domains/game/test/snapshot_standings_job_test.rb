require "test_helper"

class Game::SnapshotStandingsJobTest < ActiveSupport::TestCase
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
end
