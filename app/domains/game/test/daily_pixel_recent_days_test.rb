require "test_helper"
require "support/catalog_seeds"
require_relative "../../accounts/test/support/player_records"
require_relative "../../catalog/test/support/card_seasons"
require_relative "../../catalog/test/support/catalog_cards"
require_relative "../../catalog/test/support/season_records"
require_relative "support/daily_pixel_records"

# Game::DailyPixel::RecentDays: each recent day's players, finders and failures, with no one named.
class Game::DailyPixelRecentDaysTest < ActiveSupport::TestCase
  include CatalogSeeds
  include PlayerRecords
  include DailyPixelRecords

  NOW = Time.utc(2026, 12, 15, 9, 0)

  setup do
    @today = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!
    @yesterday = Game::DailyPixel::Draw.new.call(date: NOW.to_date - 1).value!
    @count = 0
  end

  def play!(puzzle, attempts:, found:, finished: true)
    @count += 1
    player = create_player(steam_id: (76561197960800000 + @count).to_s)
    Game::PixelPlay.create!(player_id: player.id, puzzle_id: puzzle.id, card_season_ids: Array.new(attempts) { 1_000 + it },
      found_at: (NOW if found), finished_at: (NOW if finished))
  end

  test "no puzzle means no day" do
    Game::PixelPuzzle.delete_all

    assert_empty Game::DailyPixel::RecentDays.call
  end

  test "each day lists its players, finders and failures, the latest first" do
    2.times { play!(@today, attempts: 3, found: true) }
    play!(@today, attempts: 5, found: false)
    play!(@today, attempts: 2, found: false, finished: false)
    play!(@yesterday, attempts: 1, found: true)

    today, yesterday = Game::DailyPixel::RecentDays.call

    assert_equal [ NOW.to_date, 4, 2, 1, 1, [ 0, 0, 2, 0, 0 ] ], [ today.date, today.players, today.finders, today.failures, today.playing, today.found_at ]
    assert_equal [ NOW.to_date - 1, 1, 1, 0, 0 ], [ yesterday.date, yesterday.players, yesterday.finders, yesterday.failures, yesterday.playing ]
  end

  test "a day nobody played counts zero" do
    day = Game::DailyPixel::RecentDays.call.first

    assert_equal [ 0, 0, 0, 0 ], [ day.players, day.finders, day.failures, day.playing ]
  end

  test "only the requested number of days is listed" do
    assert_equal 1, Game::DailyPixel::RecentDays.call(days: 1).size
  end
end
