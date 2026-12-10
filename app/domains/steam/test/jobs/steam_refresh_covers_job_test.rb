require "test_helper"
require "support/steam_api_stubs"
require_relative "../../../catalog/test/support/catalog_records"
require_relative "../../../catalog/test/support/card_season_records"

# The weekly cover refresh: published cards walked in batches of 100 through the
# import queue, each card's cover replaced through the Catalog operation, a failing
# card or batch never stopping the walk.
class SteamRefreshCoversJobTest < ActiveJob::TestCase
  include SteamApiStubs
  include CatalogRecords
  include CardSeasonRecords

  setup { stub_steam_api }
  teardown { unstub_steam_api }

  def cover_url(appid, capsule = "library_600x900.jpg")
    "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/#{appid}/#{capsule}?t=1745363004"
  end

  def published_card(appid, source_key: "steam:#{appid}")
    card = create_catalog_card!(source_key:, release_date: Date.new(2020, 1, 1), image_url: "https://old.example.test/#{appid}.jpg",
      store_url: "https://store.example.test/#{appid}")
    save_card_season_unvalidated!(card:, season: catalog_seasons(:one), prestige_score: 0.5, rating: 90, rarity: "common", number: appid)
    card
  end

  def published_count
    Catalog::PublishedCardCovers.call(after_id: 0, limit: 10_000).size
  end

  test "it is scheduled weekly on the import queue in development and production" do
    recurring = YAML.safe_load(Rails.root.join("config/recurring.yml").read, aliases: true)

    %w[development production].each do |env|
      entry = recurring.dig(env, "refresh_covers")
      assert_equal "Steam::RefreshCoversJob", entry["class"], env
      assert_equal "import", entry["queue"], env
      assert_match(/every sunday/, entry["schedule"], env)
    end
  end

  test "it replaces a rotated cover, leaves an unchanged one and hands over to the next batch" do
    rotated = published_card(901)
    same = published_card(902)
    same.update!(image_url: cover_url(902))
    calls = stub_get_items(901 => detailed_item(901), 902 => detailed_item(902))

    Steam::RefreshCoversJob.perform_now

    assert_equal cover_url(901), rotated.reload.image_url
    assert_equal cover_url(902), same.reload.image_url
    assert_equal [ { "language" => "english", "country_code" => "US" } ], calls.map { |call| call["context"] }
    assert_enqueued_with(job: Steam::RefreshCoversJob, args: [ same.id ], queue: "import")
  end

  test "it asks for at most 100 games a call and walks every batch to the end" do
    existing = published_count
    cards = (1..150).map { |index| published_card(10_000 + index) }
    calls = stub_get_items(cards.to_h { |card| [ card.source_key.delete_prefix("steam:").to_i, nil ] })

    perform_enqueued_jobs(only: Steam::RefreshCoversJob) { Steam::RefreshCoversJob.perform_later }

    assert_equal (existing + 150).fdiv(100).ceil, calls.size
    assert_equal 150, calls.sum { |call| call["ids"].size }
    assert_operator calls.map { |call| call["ids"].size }.max, :<=, 100
    assert_no_enqueued_jobs(only: Steam::RefreshCoversJob)
  end

  test "a card Steam does not answer, one without a cover and one from another source keep their image while the others are refreshed" do
    missing = published_card(911)
    no_cover = published_card(912)
    other = published_card(913, source_key: "other:913")
    fine = published_card(914)
    stub_get_items(911 => nil, 912 => detailed_item(912, capsule: nil), 914 => detailed_item(914))
    before = [ missing, no_cover, other ].map(&:image_url)

    Steam::RefreshCoversJob.perform_now

    assert_equal before, [ missing, no_cover, other ].map { |card| card.reload.image_url }
    assert_equal cover_url(914), fine.reload.image_url
    assert_enqueued_jobs 1, only: Steam::RefreshCoversJob
  end

  test "a card whose write raises is reported and the others are still refreshed" do
    first = published_card(921)
    second = published_card(922)
    stub_get_items(921 => detailed_item(921), 922 => detailed_item(922))
    failing_id = first.id
    original = Catalog::RefreshCardImage.method(:new)
    Catalog::RefreshCardImage.define_singleton_method(:new) do |*args, **options|
      operation = original.call(*args, **options)
      operation.define_singleton_method(:call) { |card_id:, image_url:| card_id == failing_id ? raise("boom") : super(card_id:, image_url:) }
      operation
    end
    reported = []
    subscriber = Object.new
    subscriber.define_singleton_method(:report) { |error, **| reported << error.message }
    Rails.error.subscribe(subscriber)

    Steam::RefreshCoversJob.perform_now

    assert_equal [ "boom" ], reported
    assert_equal cover_url(922), second.reload.image_url
  ensure
    Rails.error.unsubscribe(subscriber)
    Catalog::RefreshCardImage.singleton_class.remove_method(:new)
  end

  test "a rate-limited answer is retried later by the job" do
    card = published_card(931)
    calls = 0
    steam_stubs.get(ITEMS_PATH) do
      calls += 1
      [ 429, { "Content-Type" => "application/json" }, "{}" ]
    end

    Steam::RefreshCoversJob.perform_now

    assert_equal 5, calls, "the client retried its own four times first"
    assert_enqueued_with(job: Steam::RefreshCoversJob, args: [], queue: "import")
    assert_equal "https://old.example.test/931.jpg", card.reload.image_url
  end

  test "a batch still unanswered after the job's retries is skipped and the next batch is enqueued" do
    cards = (1..101).map { |index| published_card(20_000 + index) }
    steam_stubs.get(ITEMS_PATH) { [ 503, { "Content-Type" => "application/json" }, "{}" ] }
    job = Steam::RefreshCoversJob.new(0)
    job.exception_executions = { "[Steam::WebApi::Unavailable]" => Steam::RefreshCoversJob::ATTEMPTS - 1 }

    job.perform_now

    first_batch_last = Catalog::PublishedCardCovers.call(after_id: 0, limit: Steam::RefreshCoversJob::BATCH_SIZE).last.card_id
    assert_enqueued_with(job: Steam::RefreshCoversJob, args: [ first_batch_last ], queue: "import")
    assert_equal "https://old.example.test/20001.jpg", cards.first.reload.image_url
  end

  test "a batch answered with a malformed response is skipped and the walk goes on" do
    card = published_card(941)
    steam_stubs.get(ITEMS_PATH) { [ 200, { "Content-Type" => "application/json" }, "{}" ] }

    Steam::RefreshCoversJob.perform_now

    assert_equal "https://old.example.test/941.jpg", card.reload.image_url
    assert_enqueued_jobs 1, only: Steam::RefreshCoversJob
  end

  test "a broken key stops the run" do
    published_card(951)
    steam_stubs.get(ITEMS_PATH) { [ 403, { "Content-Type" => "application/json" }, "{}" ] }

    assert_no_enqueued_jobs(only: Steam::RefreshCoversJob) { Steam::RefreshCoversJob.perform_now }
  end
end
