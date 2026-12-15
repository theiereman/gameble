require "test_helper"
require "support/catalog_seeds"
require "support/share_image_art"
require_relative "support/card_seasons"

class Catalog::PixelStepsTest < ActiveSupport::TestCase
  include CatalogSeeds
  include ShareImageArt
  include CardSeasons

  def card_season_id = catalog_card_seasons(:portal_one).id
  def pngs = Catalog::PixelSteps::STEPS.map { |step| tiny_png(width: step, height: step) }
  def sides = Catalog::PixelSteps::STEPS.to_a
  def store(card_season_id: self.card_season_id, pngs: self.pngs, sides: self.sides) = Catalog::StorePixelSteps.new.call(card_season_id:, pngs:, sides:)
  def stored_events = Rails.configuration.event_store.read.of_type(Catalog::PixelStepsStored).to_a
  def service = ActiveStorage::Blob.service

  test "the nine steps are stored in one call, each under its own token, with one event" do
    tokens = store.value!

    assert_equal Catalog::PixelSteps::STEPS.to_a, tokens.keys
    assert_equal 9, tokens.values.uniq.size
    assert_equal tokens, Catalog::PixelStepTokens.call(card_season_id)
    assert_equal 1, stored_events.size
    tokens.each do |step, token|
      image = Catalog::PixelStepImage.call(card_season_id:, token:)
      assert_equal [ step, [ "pngload_buffer", step, step ] ], [ image.step, png_size(image.png) ]
    end
  end

  test "a second call stores nothing and uploads nothing" do
    tokens = store.value!

    assert_no_difference [ "ActiveStorage::Blob.count", "Catalog::PixelStep.count", -> { stored_events.size } ] do
      assert_equal tokens, store.value!
    end
  end

  test "a step whose file is lost makes the set missing, and a new call stores all nine again" do
    tokens = store.value!
    pixel_step = Catalog::PixelStep.find_by!(card_season_id:, step: 3)
    service.delete(pixel_step.image.blob.key)

    assert_nil Catalog::PixelStepTokens.stored(card_season_id)
    assert_equal tokens, Catalog::PixelStepTokens.call(card_season_id)
    assert_nil Catalog::PixelStepImage.call(card_season_id:, token: tokens.fetch(3))

    renewed = store.value!
    assert_equal renewed, Catalog::PixelStepTokens.stored(card_season_id)
    assert_equal 9, Catalog::PixelStep.where(card_season_id:).count
  end

  test "tokens are nil for a card-season with no steps, and an unknown token has no image" do
    assert_nil Catalog::PixelStepTokens.call(card_season_id)
    assert_nil Catalog::PixelStepImage.call(card_season_id:, token: "x" * 24)
    assert_nil Catalog::PixelStepImage.call(card_season_id:, token: nil)
  end

  test "the steps of a card-season in no published season are refused and leave no file" do
    catalog_seasons(:one).update_columns(status: "draft")
    uploaded = []
    upload = service.method(:upload)
    service.define_singleton_method(:upload) { |key, io, **options| uploaded << key && upload.call(key, io, **options) }

    assert_equal :card_season_not_published, store.failure
    assert_not_empty uploaded
    uploaded.each { assert_not service.exist?(it) }
    assert_equal 0, Catalog::PixelStep.count
  ensure
    service.singleton_class.send(:remove_method, :upload)
  end

  test "anything but nine PNGs of known sides is refused" do
    assert_equal :invalid_pixel_steps, store(pngs: pngs.first(8)).failure
    assert_equal :invalid_pixel_steps, store(pngs: pngs.take(8) + [ "not a png" ]).failure
    assert_equal :invalid_pixel_steps, store(sides: sides.take(8) + [ 0 ]).failure
    assert_equal 0, Catalog::PixelStep.count
  end

  test "steps of an older render version do not count" do
    store.value!
    Catalog::PixelStep.update_all(render_version: Catalog::PixelSteps::RENDER_VERSION + 1)

    assert_nil Catalog::PixelStepTokens.call(card_season_id)
  end

  test "the daily pool holds the Epic and Legendary games of the published season, Adult excluded, no theme included" do
    season_id = catalog_seasons(:one).id
    epic = catalog_card_seasons(:portal_one).id
    legendary = catalog_card_seasons(:legendary_card_one).id
    assert_equal [ epic, legendary ].sort, Catalog::DailyPixelPool.call(season_id)

    set_main_theme([ epic ], "adult")
    set_main_theme([ legendary ], "puzzle")

    assert_equal [ legendary ], Catalog::DailyPixelPool.call(season_id)
  end

  test "the daily pool of a draft season is empty" do
    catalog_seasons(:one).update_columns(status: "draft")

    assert_empty Catalog::DailyPixelPool.call(catalog_seasons(:one).id)
  end

  test "flagging a cover unusable takes its card-season out of the Daily Pixel pool, once, with one event" do
    season_id = catalog_seasons(:one).id
    flagged_id = Catalog::DailyPixelPool.call(season_id).first

    assert_equal :flagged, Catalog::FlagUnusablePixelCover.new.call(card_season_id: flagged_id).value!
    assert_equal :already_flagged, Catalog::FlagUnusablePixelCover.new.call(card_season_id: flagged_id).value!

    assert_not_includes Catalog::DailyPixelPool.call(season_id), flagged_id
    assert_equal 1, Rails.configuration.event_store.read.of_type(Catalog::PixelCoverFlaggedUnusable).count
    assert_equal :card_season_not_found, Catalog::FlagUnusablePixelCover.new.call(card_season_id: 0).failure
  end
end
