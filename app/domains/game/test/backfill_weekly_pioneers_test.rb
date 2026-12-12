require "test_helper"
require_relative "../../../../test/support/game_sets"
require_relative "support/game_packs"
require_relative "../../../../test/support/rake_tasks"
require_relative "../../../../test/support/singleton_stub"
require_relative "../../accounts/test/support/player_records"

class Game::BackfillWeeklyPioneersTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GameSets
  include GamePacks
  include RakeTasks
  include SingletonStub
  include PlayerRecords

  NOW = Time.utc(2026, 11, 18, 12)
  WEEK_ONE = Date.new(2026, 10, 26)
  WEEK_TWO = Date.new(2026, 11, 2)
  WEEK_THREE = Date.new(2026, 11, 9)
  THIS_WEEK = Date.new(2026, 11, 16)

  setup do
    _season, @cards = published_cards(8)
    travel_to NOW
  end

  def player(number, **attributes) = create_player(steam_id: (76561197960900000 + number).to_s, **attributes)

  def discover(player, card_season_ids, at:)
    Game::FirstDiscovery.insert_all!(Array(card_season_ids).map do |card_season_id|
      { card_season_id:, player_id: player.id, discovered_at: at, created_at: at, updated_at: at }
    end)
  end

  def backfill = perform_enqueued_jobs(only: Game::GrantAchievementsJob) { Game::BackfillWeeklyPioneers.new.call(now: NOW).value! }

  def pioneers = Game::WeeklyPioneer.order(:week_start).pluck(:week_start, :player_id)

  def unlocks(player) = Game::AchievementUnlock.where(player_id: player.id, achievement: "prospecting_targets_exceeded").count

  test "each past week with discoveries names its first pioneer, this week and an empty week name nobody, and a second run changes nothing" do
    one, two = player(1), player(2)
    discover(one, @cards[0, 2], at: Time.utc(2026, 10, 28))
    discover(two, @cards[2], at: Time.utc(2026, 10, 27))
    discover(two, @cards[3, 2], at: Time.utc(2026, 11, 10))
    discover(one, @cards[5], at: Time.utc(2026, 11, 17))

    assert_equal 2, backfill
    assert_equal 0, backfill

    assert_equal [ [ WEEK_ONE, one.id ], [ WEEK_THREE, two.id ] ], pioneers
    assert_equal [ 1, 1, 0 ], [ unlocks(one), unlocks(two), Game::WeeklyPioneer.where(week_start: [ WEEK_TWO, THIS_WEEK ]).count ]
    assert_equal 1, game_events(one, Game::WeeklyPioneerNamed).size
  end

  test "a tie goes to the one who reached the count first, and a banned or deleted discoverer is passed over" do
    early, late, banned = player(1), player(2), player(3, banned_at: NOW - 1.day)
    discover(banned, @cards[0, 3], at: Time.utc(2026, 11, 3))
    discover(late, @cards[3], at: Time.utc(2026, 11, 4))
    discover(early, @cards[4], at: Time.utc(2026, 11, 3))

    backfill

    assert_equal [ [ WEEK_TWO, early.id ] ], pioneers
  end

  test "a week already named is skipped, and the others are named" do
    held, other = player(1), player(2)
    discover(other, @cards[0], at: Time.utc(2026, 10, 28))
    discover(other, @cards[1], at: Time.utc(2026, 11, 3))
    Game::NameWeeklyPioneer.new.call(player: held, week_start: WEEK_ONE).value!

    assert_equal 1, backfill

    assert_equal [ [ WEEK_ONE, held.id ], [ WEEK_TWO, other.id ] ], pioneers
  end

  test "a week whose pioneer left the game is not named again, so the runner-up earns nothing" do
    winner, runner_up = player(1), player(2)
    discover(winner, @cards[0, 2], at: Time.utc(2026, 10, 28))
    discover(runner_up, @cards[2], at: Time.utc(2026, 10, 28))
    backfill

    Game::ReleasePlayer.new.call(player: winner).value!

    assert_equal 0, backfill
    assert_equal [ [ WEEK_ONE, nil ] ], pioneers
    assert_equal 0, unlocks(runner_up)
  end

  test "the task reports a failure and still succeeds, so a boot is not stopped" do
    failing = -> { Class.new { def call(**) = raise("transient") }.new }

    out = nil
    assert_error_reported(RuntimeError) do
      stub_singleton(Game::BackfillWeeklyPioneers, :new, failing) { out, = capture_io { rake_task("game:backfill_weekly_pioneers").execute } }
    end

    assert_match(/failed/, out)
  end

  test "the task names the weeks and says how many" do
    discover(player(1), @cards[0], at: Time.utc(2026, 10, 28))

    out, = capture_io { rake_task("game:backfill_weekly_pioneers").execute }

    assert_match(/1 week\(s\) named/, out)
  end
end
