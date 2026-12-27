require "test_helper"
require "support/game_packs"
require "support/rake_tasks"
require_relative "../../accounts/test/support/player_records"
require_relative "support/game_trades"
require_relative "support/mission_records"

# The one recording made when the missions are released: what the day and the week in progress already hold, in silence.
class Game::RecordFinishedMissionsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GamePacks
  include GameTrades
  include MissionRecords
  include PlayerRecords
  include RakeTasks

  TASK = "game:record_finished_missions_first_run".freeze

  setup do
    rake_task(TASK)
    @player = accounts_players(:player)
    @other = accounts_players(:moderator)
    @monday = mission_week("weekly_friends")
    travel_to((@monday + 3).in_time_zone("UTC") + 10.hours)
  end

  def boot = capture_io { rake_task(TASK).execute }.first
  def recorded(player) = mission_completions(player).pluck(:mission, :period_start)

  def trade_with_three_friends
    3.times { |index| trade!(@player, stranger(index), offered: 1, requested: 1, closed_at: (@monday + index).in_time_zone("UTC") + 12.hours) }
  end

  test "three friends traded with before the release leave one silent record, and the capsule waits on the next Monday" do
    trade_with_three_friends
    clear_enqueued_jobs

    2.times { boot }

    assert_equal [ [ "weekly_friends", @monday ] ], recorded(@player)
    assert_empty game_events(@player, Game::MissionCompleted)
    assert_empty enqueued_jobs

    travel_to((@monday + 7).in_time_zone("UTC"))
    assert_equal 1, Game::Missions::Panel.call(@player, bank: Game::BankSummary.call(@player)).waiting
  end

  test "a later boot records nothing the first one did not, that day or the next" do
    trade_with_three_friends
    assert_match(/1 finished mission/, boot)
    open_capsules!(@other, 350, on: @monday + 3)

    [ 0, 1 ].each do |days|
      travel(days.days)
      assert_match(/already recorded/, boot)
    end

    assert_equal [ [ [ "weekly_friends", @monday ] ], [] ], [ recorded(@player), recorded(@other) ]
  end

  test "a release that finds no finished mission records nothing" do
    assert_match(/ 0 finished mission/, boot)
    assert_equal 0, mission_completion_count(@player)
  end
end
