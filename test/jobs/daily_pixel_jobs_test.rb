require "test_helper"
require_relative "../support/catalog_seeds"
require_relative "../support/share_image_art"
require_relative "../../app/domains/catalog/test/support/pixel_step_records"
require_relative "../../app/domains/game/test/support/daily_pixel_records"

class DailyPixelJobsTest < ActiveJob::TestCase
  include CatalogSeeds
  include ShareImageArt
  include PixelStepRecords
  include DailyPixelRecords

  NOW = Time.utc(2026, 12, 15, 10, 0)

  setup do
    stub_share_image_art
    [ catalog_card_seasons(:portal_one), catalog_card_seasons(:legendary_card_one) ].each { use_steam_art(it.id) }
  end

  teardown { unstub_share_image_art }

  def puzzles = daily_pixel_puzzles
  def render_all = perform_enqueued_jobs(only: DailyPixelStepsJob)
  def unreadable_cover
    original = DailyPixelCover.method(:new)
    DailyPixelCover.define_singleton_method(:new) { |*| raise Vips::Error, "unreadable" }
    yield
  ensure
    DailyPixelCover.define_singleton_method(:new, original)
  end

  def tokens_of(puzzle) = Catalog::PixelStepTokens.call(puzzle.card_season_id)

  test "before the launch date nothing is drawn, and from the day before only the launch day is" do
    original = Rails.configuration.x.daily_pixel.launch_on
    Rails.configuration.x.daily_pixel.launch_on = NOW.to_date + 1
    stub_art

    DailyPixelJob.perform_now(now: NOW)

    assert_equal [ NOW.to_date + 1 ], puzzles.map(&:puzzle_date)
  ensure
    Rails.configuration.x.daily_pixel.launch_on = original
  end

  test "twice over, today's and tomorrow's puzzles exist once, each with its nine steps at the grid sizes" do
    2.times { stub_art }

    DailyPixelJob.perform_now(now: NOW)
    assert_enqueued_jobs 2, only: DailyPixelStepsJob
    render_all
    DailyPixelJob.perform_now(now: NOW)

    assert_equal [ NOW.to_date, NOW.to_date + 1 ], puzzles.map(&:puzzle_date)
    assert_no_enqueued_jobs only: DailyPixelStepsJob
    puzzles.each do |puzzle|
      tokens = tokens_of(puzzle)
      sizes = tokens.values.map { png_size(Catalog::PixelStepImage.call(card_season_id: puzzle.card_season_id, token: it).png) }
      assert_equal DailyPixelCover::GRIDS.map { [ "pngload_buffer", it, it ] }, sizes
    end
    assert_equal 18, pixel_step_count
  end

  test "a rerun on drawn and rendered puzzles writes and enqueues nothing" do
    2.times { stub_art }
    DailyPixelJob.perform_now(now: NOW)
    render_all
    stub_share_image_art

    assert_no_difference [ -> { daily_pixel_puzzle_count }, -> { pixel_step_count }, "ActiveStorage::Blob.count" ] do
      DailyPixelJob.perform_now(now: NOW)
    end
    assert_no_enqueued_jobs only: DailyPixelStepsJob
  end

  test "the steps are stored from the cover cut square, the nine of them different from the first to the last" do
    stub_art
    puzzle = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!

    DailyPixelStepsJob.perform_now(puzzle.card_season_id)

    pngs = tokens_of(puzzle).values.map { Catalog::PixelStepImage.call(card_season_id: puzzle.card_season_id, token: it).png }
    assert_equal 9, pngs.uniq.size
  end

  test "a cover that cannot be cut stores nothing, is reported, keeps the puzzle, and leaves it not ready until the next run" do
    puzzle = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!
    stub_art
    unreadable_cover { assert_error_reported(Vips::Error) { DailyPixelStepsJob.perform_now(puzzle.card_season_id) } }
    assert_nil tokens_of(puzzle)
    assert_equal [ puzzle.id ], puzzles.map(&:id)

    stub_share_image_art
    stub_art
    DailyPixelStepsJob.perform_now(puzzle.card_season_id)

    assert_not_nil tokens_of(puzzle)
  end

  test "an unusable cover is reported, flagged, and the unplayed puzzle is redrawn on another game" do
    travel_to NOW do
      puzzle = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!
      stub_art(status: 404)

      assert_error_reported(CardShareImage::Art::Unusable) { DailyPixelStepsJob.perform_now(puzzle.card_season_id) }

      assert_nil tokens_of(puzzle)
      assert_not_includes Catalog::DailyPixelPool.call(puzzle.season_id), puzzle.card_season_id
      assert_equal 1, puzzles.count
      assert_not_equal puzzle.card_season_id, puzzles.first.card_season_id
    end
  end

  test "an unreachable cover is reported and retried, the puzzle and the pool left as they are" do
    travel_to NOW do
      puzzle = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!
      stub_art(status: 503)

      assert_error_reported(CardShareImage::Art::Unreachable) { DailyPixelStepsJob.perform_now(puzzle.card_season_id) }

      assert_nil tokens_of(puzzle)
      assert_includes Catalog::DailyPixelPool.call(puzzle.season_id), puzzle.card_season_id
      assert_equal [ puzzle.card_season_id ], puzzles.map(&:card_season_id)
    end
  end

  test "an unusable cover of a puzzle that has plays leaves it as it is and reports that it could not be redrawn" do
    travel_to NOW do
      puzzle = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!
      daily_pixel_play!(puzzle, accounts_players(:player), attempts: 1, found: false)
      stub_art(status: 404)

      assert_error_reported(DailyPixelStepsJob::NotRedrawn) do
        assert_error_reported(CardShareImage::Art::Unusable) { DailyPixelStepsJob.perform_now(puzzle.card_season_id) }
      end

      assert_equal [ puzzle.card_season_id ], puzzles.map(&:card_season_id)
    end
  end

  test "the render of a card-season runs one at a time" do
    assert_equal 1, DailyPixelStepsJob.concurrency_limit
    assert_equal "DailyPixelStepsJob/7", DailyPixelStepsJob.new(7).concurrency_key
  end

  test "the render waits on the pixel steps queue" do
    assert_equal "pixel_steps", DailyPixelStepsJob.new.queue_name
  end
end
