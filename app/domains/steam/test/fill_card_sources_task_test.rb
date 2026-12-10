require "test_helper"
require "support/rake_tasks"
require_relative "../../catalog/test/support/catalog_records"
require_relative "../../catalog/test/support/card_season_records"

# steam:fill_card_sources: the cards and card-seasons an import wrote before
# they carried developers, franchises, themes and review counts get them
# from the stored Steam apps, without a new import.
class Steam::FillCardSourcesTaskTest < ActiveSupport::TestCase
  include RakeTasks
  include CatalogRecords
  include CardSeasonRecords

  setup { rake_task("steam:fill_card_sources") }

  def fill_card_sources
    capture_io { rake_task("steam:fill_card_sources").execute }.first
  end

  def details(developer, franchise)
    { "basic_info" => { "developers" => [ { "name" => developer } ], "franchises" => [ { "name" => franchise } ] } }
  end

  # Cards for `appids` imported by a completed run, then stripped of what
  # the imports before did not store.
  def imported_before(*appids)
    run = Steam::ImportRun.create!(status: :running, step: "cards", cursor: { "step" => "cards", "last_appid" => 0 },
      counts: { "apps_listed" => 0 }, started_at: 1.minute.ago)
    Steam::App.insert_all(appids.map do |appid|
      { appid:, name: "Game #{appid}", import_run_id: run.id, reviewed_run_id: run.id, details_run_id: run.id,
        review_count: 1_000 + appid, review_percent_positive: 90, name_en: "Game #{appid}", name_fr: "Jeu #{appid}",
        release_on: Date.new(2011, 4, 19), tag_ids: [], image_url: "https://example.test/#{appid}.jpg",
        details: details("Studio &amp; #{appid}", "Series #{appid}") }
    end)
    Steam::ImportCardsPage.new.call(import_run_id: run.id, cursor: run.reload.cursor)
    Catalog::PromoteStagedBatch.new.call(batch_token: run.token, season_number: Catalog::DraftSeasonNumber.call).value!
    clear_imported_card_credits!
    clear_review_counts!
  end

  def card(appid)
    card_by_source_key("steam:#{appid}")
  end

  test "a first run fills the cards and every card-season without a count, published ones included; a second changes nothing" do
    imported_before(10, 20)
    published = Catalog::DraftSeason.call
    rate(card_season_ids(published.id), 1)
    published.update_columns(status: "published", published_at: Time.current)
    Steam::App.insert_all([ { appid: 30, name: "No card", import_run_id: Steam::ImportRun.last.id, review_count: 5,
      details: details("Elsewhere", "Nothing") } ])

    output = fill_card_sources

    assert_includes output, "2 card(s) and 2 card-season(s) filled"
    assert_equal [ [ "Studio & 10" ], [ "Series 10" ] ], [ card(10).developers, card(10).franchises ]
    assert_equal [ 1_010 ], card(10).card_seasons.pluck(:review_count)
    assert_equal [ 1_020 ], card(20).card_seasons.pluck(:review_count)
    assert_not card_with_source_key?("steam:30")

    snapshot = -> { [ card_values(:developers, :franchises, :updated_at), card_season_values(:review_count, :updated_at) ] }
    before = snapshot.call

    assert_includes fill_card_sources, "0 card(s) and 0 card-season(s) filled"
    assert_equal before, snapshot.call
  end

  test "a card imported with a genre from before themes gets the themes of its five most-voted tags" do
    imported_before(10, 20)
    Steam::Tag.insert_all([ { tagid: 1664, name: "Puzzle" }, { tagid: 492, name: "Indie" }, { tagid: 122, name: "RPG" },
      { tagid: 1, name: "Action" }, { tagid: 2, name: "Casual" }, { tagid: 3, name: "Singleplayer" }, { tagid: 4, name: "Multiplayer" } ])
    Steam::App.where(appid: 10).update_all(tag_ids: [ 492, 1664, 1, 2, 3, 4, 122 ])
    update_cards!(%w[steam:10 steam:20], genres: [ "action" ])

    fill_card_sources

    assert_equal [ %w[puzzle], [] ], [ card(10).genres, card(20).genres ]
    assert_includes fill_card_sources, "0 card(s) and 0 card-season(s) filled"
  end

  test "an app whose review count is gone still gives its card the names; its card-seasons keep no count" do
    imported_before(10)
    Steam::App.where(appid: 10).update_all(review_count: nil, review_exclusion: "unavailable")

    assert_includes fill_card_sources, "1 card(s) and 0 card-season(s) filled"
    assert_equal [ [ "Studio & 10" ], [ "Series 10" ] ], [ card(10).developers, card(10).franchises ]
    assert_equal [ nil ], card(10).card_seasons.pluck(:review_count)
  end

  test "apps are walked in batches past the first thousand" do
    imported_before(10)
    Steam::App.insert_all((1_001..2_100).map { |appid| { appid:, name: "Game #{appid}", import_run_id: Steam::ImportRun.last.id, review_count: 1, details: {} } })
    Steam::App.where(appid: 10).update_all(appid: 2_200)
    update_cards!("steam:10", source_key: "steam:2200")

    assert_includes fill_card_sources, "1 card(s) and 1 card-season(s) filled"
    assert_equal [ "Studio & 10" ], card_by_source_key("steam:2200").developers
  end
end
