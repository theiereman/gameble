require "test_helper"
require "support/catalog_seeds"
require_relative "../../accounts/test/support/player_records"
require_relative "../../catalog/test/support/card_seasons"
require_relative "../../catalog/test/support/catalog_cards"
require_relative "../../catalog/test/support/season_records"
require_relative "support/daily_pixel_records"

class Game::DailyPixelDayNumbersTest < ActiveSupport::TestCase
  include CatalogSeeds
  include PlayerRecords
  include DailyPixelRecords

  NOW = Time.utc(2026, 12, 15, 9, 0)

  setup do
    @puzzle = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!
    @yesterday = Game::DailyPixel::Draw.new.call(date: NOW.to_date - 1).value!
    @count = 0
  end

  def play!(puzzle, attempts:, found:, finished: true)
    @count += 1
    player = create_player(steam_id: (76561197960800000 + @count).to_s)
    daily_pixel_play!(puzzle, player, attempts:, found:, finished:)
  end

  def numbers(puzzle = @puzzle) = Game::DailyPixel::DayNumbers.call(puzzle_token: puzzle.token)

  test "a day nobody played counts zero everywhere" do
    result = numbers

    assert_equal [ [ 0, 0, 0, 0, 0 ], 0, 0 ], [ result.found_at, result.failed, result.players ]
  end

  test "finds are counted by their attempts and failures apart" do
    [ 1, 3, 3, 5 ].each { play!(@puzzle, attempts: it, found: true) }
    2.times { play!(@puzzle, attempts: 5, found: false) }

    result = numbers

    assert_equal [ 1, 0, 2, 0, 1 ], result.found_at
    assert_equal 2, result.failed
    assert_equal 6, result.players
    assert_equal 2, result.peak
  end

  test "a game still being played is not counted" do
    play!(@puzzle, attempts: 2, found: false, finished: false)

    assert_equal 0, numbers.players
  end

  test "another day's plays never count" do
    play!(@yesterday, attempts: 2, found: true)
    play!(@yesterday, attempts: 5, found: false)
    play!(@puzzle, attempts: 4, found: true)

    assert_equal [ [ 0, 0, 0, 1, 0 ], 0 ], [ numbers.found_at, numbers.failed ]
    assert_equal [ [ 0, 1, 0, 0, 0 ], 1 ], [ numbers(@yesterday).found_at, numbers(@yesterday).failed ]
  end

  test "an unknown puzzle counts zero" do
    assert_equal 0, Game::DailyPixel::DayNumbers.call(puzzle_token: "x" * 24).players
  end

  test "the numbers are kept for a minute, except for the player whose game just ended" do
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    play!(@puzzle, attempts: 2, found: true)
    assert_equal 1, numbers.players

    own = create_player(steam_id: "76561197960899999")
    daily_pixel_play!(@puzzle, own, attempts: 3, found: true)
    assert_equal 1, numbers.players
    assert_equal 2, Game::DailyPixel::DayNumbers.call(puzzle_token: @puzzle.token, player: own).players
    assert_equal 1, Game::DailyPixel::DayNumbers.call(puzzle_token: @puzzle.token, player: own, now: Time.current + 2.minutes).players

    travel 2.minutes
    assert_equal 2, numbers.players
  ensure
    Rails.cache = original
  end
end
