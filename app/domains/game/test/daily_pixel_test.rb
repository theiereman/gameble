require "test_helper"
require "support/catalog_seeds"
require "vips"
require_relative "../../catalog/test/support/card_seasons"
require_relative "../../catalog/test/support/catalog_cards"
require_relative "../../catalog/test/support/season_records"
require_relative "support/daily_pixel_records"

# The daily puzzle: the Paris clock's steps, the draw from the season's bag (never Adult, no repeat before the bag is
# empty, a new lap when it is, a new bag for a new season, a rerun changes nothing) and what the queries serve.
class Game::DailyPixelTest < ActiveSupport::TestCase
  include CatalogSeeds
  include CardSeasons
  include CatalogCards
  include SeasonRecords
  include DailyPixelRecords

  Clock = Game::DailyPixel::Clock

  DAY = Date.new(2026, 12, 15)

  def draw(date) = Game::DailyPixel::Draw.new.call(date:)
  def puzzles = daily_pixel_puzzles
  def pool = Catalog::DailyPixelPool.call(catalog_seasons(:one).id)

  def add_epics(count, season_id: catalog_seasons(:one).id)
    base = card_season_values(:number, season_id:).max || 0
    count.times.map do |index|
      card = card!(source_key: "src:9#{season_id}#{index}", slug: "extra-#{season_id}-#{index}", release_date: Date.new(2020, 1, 1),
        image_url: "https://images.example.test/9#{index}.jpg", store_url: "https://store.example.test/9#{index}")
      insert_card_season!(card_id: card.id, season_id:, prestige_score: 0.8, rating: 80.0, rarity: 4, number: base + index + 1)
    end
  end

  def paris(*parts) = ActiveSupport::TimeZone["Europe/Paris"].local(*parts).utc

  test "the step is 1 before 7:00 Paris, then one more every two hours, 9 from 21:00 and after" do
    {
      paris(2026, 12, 15, 0, 0) => 1, paris(2026, 12, 15, 6, 59) => 1, paris(2026, 12, 15, 7, 0) => 2, paris(2026, 12, 15, 8, 59) => 2,
      paris(2026, 12, 15, 9, 0) => 3, paris(2026, 12, 15, 10, 0) => 3, paris(2026, 12, 15, 20, 59) => 8, paris(2026, 12, 15, 21, 0) => 9,
      paris(2026, 12, 15, 23, 59) => 9, paris(2026, 12, 16, 0, 30) => 9, paris(2026, 12, 16, 1, 30) => 9
    }.each { |now, step| assert_equal step, Clock.step(now, DAY), now.to_s }
  end

  test "the steps are the same wall-clock hours on the 23-hour and the 25-hour days, their boundaries correct in UTC" do
    short, long = Date.new(2027, 3, 28), Date.new(2026, 10, 25)

    assert_equal [ 1, 2 ], [ Time.utc(2027, 3, 28, 4, 59), Time.utc(2027, 3, 28, 5, 0) ].map { Clock.step(it, short) }
    assert_equal [ 8, 9 ], [ Time.utc(2027, 3, 28, 18, 59), Time.utc(2027, 3, 28, 19, 0) ].map { Clock.step(it, short) }
    assert_equal [ 1, 2 ], [ Time.utc(2026, 10, 25, 5, 59), Time.utc(2026, 10, 25, 6, 0) ].map { Clock.step(it, long) }
    assert_equal [ 8, 9 ], [ Time.utc(2026, 10, 25, 19, 59), Time.utc(2026, 10, 25, 20, 0) ].map { Clock.step(it, long) }
    assert_equal Time.utc(2027, 3, 28, 5, 0), Clock.next_change(Time.utc(2027, 3, 28, 1, 0), short)
    assert_equal Time.utc(2026, 10, 25, 6, 0), Clock.next_change(Time.utc(2026, 10, 25, 1, 0), long)
  end

  test "the next change is the next step boundary, then the daily reset after step 9" do
    assert_equal paris(2026, 12, 15, 7, 0), Clock.next_change(paris(2026, 12, 15, 6, 59), DAY)
    assert_equal paris(2026, 12, 15, 9, 0), Clock.next_change(paris(2026, 12, 15, 7, 0), DAY)
    assert_equal paris(2026, 12, 15, 21, 0), Clock.next_change(paris(2026, 12, 15, 20, 59), DAY)
    assert_equal Time.utc(2026, 12, 16, 0, 0), Clock.next_change(paris(2026, 12, 15, 21, 0), DAY)
    assert_equal Time.utc(2026, 12, 16, 0, 0), Clock.next_change(paris(2026, 12, 16, 0, 30), DAY)
  end

  test "a draw writes one puzzle, a unique game of the published season, never Adult, Epic or Legendary only" do
    add_epics(3)
    set_main_theme(pool.first(2), "adult")
    allowed = pool

    puzzle = draw(DAY).value!

    assert_equal 1, puzzles.count
    assert_includes allowed, puzzle.card_season_id
    assert_equal [ catalog_seasons(:one).id, 1, DAY ], [ puzzle.season_id, puzzle.lap, puzzle.puzzle_date ]
    assert_match(/\A[1-9A-HJ-NP-Za-km-z]{24}\z/, puzzle.token)
    assert_equal 1, Rails.configuration.event_store.read.of_type(Game::DailyPixelDrawn).count
  end

  test "a rerun returns the same puzzle and writes nothing" do
    first = draw(DAY).value!

    assert_no_difference [ -> { daily_pixel_puzzle_count }, -> { Rails.configuration.event_store.read.of_type(Game::DailyPixelDrawn).count } ] do
      assert_equal first, draw(DAY).value!
    end
  end

  test "no game comes twice in a lap, and when the bag is empty the next puzzle opens the next lap" do
    add_epics(2)
    size = pool.size

    drawn = (0...size + 1).map { draw(DAY + it).value! }

    assert_equal [ 1 ], drawn.first(size).map(&:lap).uniq
    assert_equal size, drawn.first(size).map(&:card_season_id).uniq.size
    assert_equal 2, drawn.last.lap
    assert_equal [ 1, 2 ], puzzles.reorder(:lap).group(:lap).count.keys.sort
  end

  test "a season published after a lap starts a new bag at lap 1" do
    old_puzzle = draw(DAY).value!
    next_season = published_season!(number: 2)
    add_epics(1, season_id: next_season.id)

    puzzle = draw(DAY + 1).value!

    assert_equal [ next_season.id, 1 ], [ puzzle.season_id, puzzle.lap ]
    assert_not_equal old_puzzle.season_id, puzzle.season_id
  end

  test "a pool that is empty fails, and writes nothing" do
    set_main_theme(pool, "adult")

    assert_equal :empty_pool, draw(DAY).failure
    assert_equal 0, puzzles.count
  end

  test "with no published season there is nothing to draw" do
    catalog_seasons(:one).update_columns(status: "draft")

    assert_equal :no_season, draw(DAY).failure
  end

  test "current serves the step of the Paris clock under tokens, only once the steps are stored, and only for the UTC day's puzzle" do
    now = paris(2026, 12, 15, 10, 0)
    puzzle = draw(DAY).value!
    assert_nil Game::DailyPixel::Current.call(now:)
    assert_equal [ puzzle.card_season_id ], Game::DailyPixel::Pending.call(now:)

    store_steps(puzzle.card_season_id)
    frame = Game::DailyPixel::Current.call(now:)

    assert_equal [ puzzle.token, 3, paris(2026, 12, 15, 11, 0) ], [ frame.token, frame.step, frame.next_change ]
    assert_equal tokens(puzzle).fetch(3), frame.step_token
    assert_empty Game::DailyPixel::Pending.call(now:)
    assert_nil Game::DailyPixel::Current.call(now: now + 2.days)
  end

  test "the reward is the five odds of the capsule now, from the top rarity down, falling with the clock and with each miss" do
    top = Game::DailyPixel::Reward.call(date: DAY, misses: 0, now: paris(2026, 12, 15, 6, 0))
    later = Game::DailyPixel::Reward.call(date: DAY, misses: 0, now: paris(2026, 12, 15, 14, 0))
    missed = Game::DailyPixel::Reward.call(date: DAY, misses: 2, now: paris(2026, 12, 15, 14, 0))

    assert_equal %i[legendary epic rare uncommon common], top.map(&:rarity)
    assert_equal [ 300, 700, 2_500, 6_500, 0 ], top.map(&:weight)
    assert_equal Game::PackRules.call.odds_total, later.sum(&:weight)
    assert_operator later.first.weight, :<, top.first.weight
    assert_operator missed.first.weight, :<, later.first.weight
  end

  test "the Paris time is the wall clock of the puzzle" do
    assert_equal [ 10, 0 ], Game::DailyPixel::ParisTime.call(Time.utc(2026, 12, 15, 9, 0)).then { [ it.hour, it.min ] }
    assert_equal 11, Game::DailyPixel::ParisTime.call(Time.utc(2026, 7, 15, 9, 0)).hour
  end

  test "a step above the clock's, another day's puzzle or an unknown token has no image" do
    now = paris(2026, 12, 15, 10, 0)
    puzzle = draw(DAY).value!
    store_steps(puzzle.card_season_id)
    tokens = tokens(puzzle)
    image = ->(step_token, at: now, puzzle_token: puzzle.token) { Game::DailyPixel::StepImage.call(puzzle_token:, step_token:, now: at) }

    assert_equal 3, png_size(image.call(tokens.fetch(3)).png)[1]
    assert_equal paris(2026, 12, 15, 11, 0), image.call(tokens.fetch(1)).next_change
    assert_nil image.call(tokens.fetch(4))
    assert_nil image.call(tokens.fetch(9))
    assert_not_nil image.call(tokens.fetch(9), at: paris(2026, 12, 15, 21, 0))
    assert_nil image.call(tokens.fetch(1), at: now + 1.day)
    assert_nil image.call("x" * 24)
    assert_nil image.call(tokens.fetch(1), puzzle_token: "y" * 24)
    assert_nil image.call(tokens.fetch(1), puzzle_token: nil)
  end

  private

  def tiny_png(width:, height:) = Vips::Image.black(width, height).new_from_image([ 10, 20, 30 ]).cast(:uchar).copy(interpretation: :srgb).pngsave_buffer

  def png_size(png)
    image = Vips::Image.new_from_buffer(png, "")
    [ image.get("vips-loader"), image.width, image.height ]
  end

  def store_steps(card_season_id)
    sides = Catalog::PixelSteps::STEPS.to_a
    Catalog::StorePixelSteps.new.call(card_season_id:, pngs: sides.map { tiny_png(width: it, height: it) }, sides:).value!
  end

  def tokens(puzzle) = Catalog::PixelStepTokens.call(puzzle.card_season_id)
end
