require "test_helper"
require_relative "../../../../test/support/active_titles"
require_relative "../../catalog/test/support/season_records"

class Game::PublicMetricsTest < ActiveSupport::TestCase
  include ActiveTitles
  include SeasonRecords

  NOW = Time.utc(2026, 12, 9, 12)

  setup do
    travel_to NOW
    catalog_seasons(:one).update_columns(published_at: NOW - 10.days)
    @owner = accounts_players(:player)
    @viewer = accounts_players(:moderator)
  end

  def count_sets(player, count)
    first = Game::SetTier.count + 900_000
    Game::SetTier.insert_all!(Array.new(count) { { player_id: player.id, set_id: first + it, tier: "complete", reached_by: "trade", reached_at: NOW - 3.days } })
  end

  def metrics(viewer = @viewer) = Game::PublicMetrics.for(@owner, viewer, now: NOW)

  test "a player with a post shows the post, the season figure and the rank in the race" do
    wear_post(@owner, service: "archives", grade: 3)
    count_sets(@owner, 3)
    leader = accounts_players(:administrator)
    wear_post(leader, service: "archives", grade: 3)
    count_sets(leader, 5)

    result = metrics

    assert_equal [ "archives", 3, false, 3, 2 ], [ result.service, result.grade, result.seat_held, result.season_figure, result.rank ]
  end

  test "a player below the seat grade has a figure and no rank" do
    wear_post(@owner, service: "archives", grade: 2)
    count_sets(@owner, 2)

    assert_equal [ 2, nil ], metrics.then { [ it.season_figure, it.rank ] }
  end

  test "a player with no post reads as no post, figures at zero" do
    assert_equal Game::OwnMetrics::Post.none, metrics
  end

  test "a player whose post is suspended reads as no post" do
    Game::ServiceGrade.insert_all!([ { player_id: @owner.id, service: "archives", grade: 3 } ])
    Game::PlayerState.upsert({ player_id: @owner.id, worn_service: "archives" }, unique_by: :player_id)
    claim_bonus_days(@owner, 1, last: Game::DailyBonusClaim.day_of(NOW) - 40)

    assert_equal Game::OwnMetrics::Post.none, metrics
  end

  test "a profile the viewer cannot see reads as nothing" do
    wear_post(@owner, service: "archives", grade: 3)
    @owner.update!(visibility: "private")

    assert_nil metrics(nil)
  end
end
