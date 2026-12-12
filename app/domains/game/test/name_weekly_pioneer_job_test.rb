require "test_helper"
require_relative "../../../../test/support/game_sets"
require_relative "support/game_packs"
require_relative "../../../../test/support/singleton_stub"
require_relative "../../accounts/test/support/player_records"

class Game::NameWeeklyPioneerJobTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GameSets
  include GamePacks
  include SingletonStub
  include PlayerRecords

  MONDAY = Time.utc(2026, 11, 16, 0, 5)
  LAST_WEEK = Date.new(2026, 11, 9)

  setup { _season, @cards = published_cards(8) }

  def player(number, **attributes) = create_player(steam_id: (76561197960900000 + number).to_s, **attributes)

  def discover(player, card_season_ids, at:)
    Game::FirstDiscovery.insert_all!(Array(card_season_ids).map do |card_season_id|
      { card_season_id:, player_id: player.id, discovered_at: at, created_at: at, updated_at: at }
    end)
  end

  def name_pioneer = perform_enqueued_jobs(only: Game::GrantAchievementsJob) { travel_to(MONDAY) { Game::NameWeeklyPioneerJob.perform_now } }

  def pioneers = Game::WeeklyPioneer.pluck(:player_id, :week_start)

  def unlocked?(player) = Game::AchievementUnlock.exists?(player_id: player.id, achievement: "prospecting_targets_exceeded")

  test "Monday's run names last week's first pioneer once, the one who reached the count first, and grants the achievement" do
    first, later = player(1), player(2)
    discover(first, @cards[0, 3], at: Time.utc(2026, 11, 12))
    discover(later, @cards[3, 2], at: Time.utc(2026, 11, 10))
    discover(later, @cards[5], at: Time.utc(2026, 11, 14))

    2.times { name_pioneer }

    assert_equal [ [ first.id, LAST_WEEK ] ], pioneers
    assert_equal 1, game_events(first, Game::WeeklyPioneerNamed).size
    assert unlocked?(first)
    assert_not unlocked?(later)
  end

  test "a week already named is not named again" do
    pioneer = player(1)

    Game::NameWeeklyPioneer.new.call(player: pioneer, week_start: LAST_WEEK).value!

    assert_equal :already_named, Game::NameWeeklyPioneer.new.call(player: player(2), week_start: LAST_WEEK).failure
    assert_equal [ [ pioneer.id, LAST_WEEK ] ], pioneers
  end

  test "a banned top discoverer is passed over for the next player in good standing" do
    banned, next_one = player(1, banned_at: MONDAY - 1.day), player(2)
    discover(banned, @cards[0, 3], at: Time.utc(2026, 11, 12))
    discover(next_one, @cards[3], at: Time.utc(2026, 11, 12))

    name_pioneer

    assert_equal [ [ next_one.id, LAST_WEEK ] ], pioneers
  end

  test "a winner banned between the ranking and the naming is passed over for the next one in the ranking" do
    first, next_one = player(1), player(2)
    discover(first, @cards[0, 3], at: Time.utc(2026, 11, 12))
    discover(next_one, @cards[3], at: Time.utc(2026, 11, 12))
    lookup = Accounts::PlayerById.method(:call)
    banned_first = ->(id) { lookup.call(id).tap { it.banned_at = MONDAY if it.id == first.id } }

    stub_singleton(Accounts::PlayerById, :call, banned_first) { name_pioneer }

    assert_equal [ [ next_one.id, LAST_WEEK ] ], pioneers
    assert unlocked?(next_one)
  end

  test "this week's discoveries do not count for last week, and a week without any names nobody" do
    discover(player(1), @cards[0, 3], at: Time.utc(2026, 11, 16))
    discover(player(2), @cards[3], at: Time.utc(2026, 11, 8, 23, 59))

    name_pioneer

    assert_empty pioneers
    assert_empty Game::AchievementUnlock.where(achievement: "prospecting_targets_exceeded")
  end

  test "a discovery at last Monday's first instant counts, and a missed Monday can be named again by passing its time" do
    pioneer = player(1)
    discover(pioneer, @cards[0], at: Time.utc(2026, 11, 9))

    perform_enqueued_jobs(only: Game::GrantAchievementsJob) { Game::NameWeeklyPioneerJob.perform_now(now: MONDAY) }

    assert_equal [ [ pioneer.id, LAST_WEEK ] ], pioneers
    assert unlocked?(pioneer)
  end

  test "the week's first pioneer is named every Monday in development and production" do
    recurring = YAML.safe_load(Rails.root.join("config/recurring.yml").read, aliases: true)

    %w[development production].each do |env|
      assert_equal({ "class" => "Game::NameWeeklyPioneerJob", "queue" => "default", "schedule" => "every monday at 12:05am" },
        recurring.dig(env, "name_weekly_pioneer"), env)
    end
  end
end
