require "test_helper"

class Game::SnapshotServiceStandingsTest < ActiveSupport::TestCase
  WEEK = Date.new(2026, 11, 30)

  setup do
    @member = accounts_players(:player)
    @other = accounts_players(:moderator)
    Game::ServiceStanding.insert_all!(Game::Services::KEYS.flat_map do |service|
      [ { player_id: @member.id, service:, figure: 7, percentile: 80 }, { player_id: @other.id, service:, figure: 3, percentile: 20 } ]
    end)
    Game::ServiceThreshold.insert_all!(Game::Services::KEYS.flat_map do |service|
      Game::Services::GRADES.map { { service:, grade: it.grade, value: 10 * it.grade, computed_on: WEEK } }
    end)
  end

  def snapshot(week = WEEK) = Game::SnapshotServiceStandings.new.call(week_start: week).value!

  def rows(week = WEEK) = Game::ServiceSnapshot.where(week_start: week).order(:player_id, :service).pluck(:player_id, :service, :figure, :percentile)

  test "the week gets a row per member and service and a row per threshold" do
    snapshot

    assert_equal Game::ServiceStanding.order(:player_id, :service).pluck(:player_id, :service, :figure, :percentile), rows
    assert_equal Game::ServiceThreshold.order(:service, :grade).pluck(:service, :grade, :value),
      Game::ServiceThresholdSnapshot.where(week_start: WEEK).order(:service, :grade).pluck(:service, :grade, :value)
  end

  test "a second run in the same week changes nothing and leaves one row per key" do
    snapshot
    before = Game::ServiceSnapshot.order(:id).pluck(:id, :updated_at) + Game::ServiceThresholdSnapshot.order(:id).pluck(:id, :updated_at)

    snapshot

    assert_equal before, Game::ServiceSnapshot.order(:id).pluck(:id, :updated_at) + Game::ServiceThresholdSnapshot.order(:id).pluck(:id, :updated_at)
    assert_equal 10, Game::ServiceSnapshot.count
    assert_equal 20, Game::ServiceThresholdSnapshot.count
  end

  test "a rerun after the standings moved refreshes the week and drops a member no longer in the standings" do
    snapshot
    Game::ServiceStanding.where(player_id: @other.id).delete_all
    Game::ServiceStanding.where(player_id: @member.id, service: "archives").update_all(figure: 9, percentile: 90)

    snapshot

    assert_equal [ @member.id ], Game::ServiceSnapshot.distinct.pluck(:player_id)
    assert_equal [ 9, 90 ], Game::ServiceSnapshot.where(week_start: WEEK, service: "archives").pick(:figure, :percentile)
  end

  test "only the 13 newest weeks are kept, in both tables" do
    14.times { |index| snapshot(WEEK - 7 * (13 - index)) }

    weeks = Game::ServiceSnapshot.distinct.order(:week_start).pluck(:week_start)
    assert_equal 13, weeks.size
    assert_equal WEEK - 7 * 12, weeks.first
    assert_equal WEEK, weeks.last
    assert_equal weeks, Game::ServiceThresholdSnapshot.distinct.order(:week_start).pluck(:week_start)
  end

  test "an earlier week is left alone when fewer than 13 are stored" do
    snapshot(WEEK - 7)
    snapshot

    assert_equal [ WEEK - 7, WEEK ], Game::ServiceSnapshot.distinct.order(:week_start).pluck(:week_start)
  end
end
