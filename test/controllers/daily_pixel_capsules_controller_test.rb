require "test_helper"
require_relative "../support/catalog_seeds"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/card_seasons"
require_relative "../../app/domains/catalog/test/support/catalog_cards"
require_relative "../../app/domains/catalog/test/support/pixel_step_records"
require_relative "../../app/domains/game/test/support/daily_pixel_records"

class DailyPixelCapsulesControllerTest < ActionDispatch::IntegrationTest
  include CatalogSeeds
  include CardSeasons
  include CatalogCards
  include CountingRateLimit
  include PixelStepRecords
  include SteamSignIn
  include DailyPixelRecords

  NOW = Time.utc(2026, 12, 15, 9, 0)
  STREAM = { "Accept" => "text/vnd.turbo-stream.html" }.freeze

  setup do
    @player = accounts_players(:player)
    game_in_season!(season_id: catalog_seasons(:one).id, slug: "extra-game", title: "Extra Game", french_title: "Jeu en plus")
    @puzzle = Game::DailyPixel::Draw.new(random: Random.new(1)).call(date: NOW.to_date).value!
    store_pixel_steps!(@puzzle.card_season_id)
    @card = Catalog::CardViews.call([ @puzzle.card_season_id ], locale: "en").fetch(@puzzle.card_season_id)
    sign_in(@player)
  end

  def win = Game::DailyPixel::Answer.new.call(player: @player, puzzle_token: @puzzle.token, slug: @card.id, season_number: @card.season_number, now: NOW).value!
  def collect(headers = {}, locale: :en) = travel_to(NOW) { post daily_pixel_capsule_path(locale:), headers: }
  def capsule_count(player = @player) = Game::BankSummary.call(player)[:special]

  test "collecting answers with the panel, the capsule block, the chip, the menu and a toast" do
    win

    collect(STREAM)

    assert_response :success
    assert_equal 1, capsule_count
    assert_select "turbo-stream[action=update][target=daily-pixel-panel] .daily-pixel-panel__note", "in your special capsules"
    assert_select "turbo-stream[action=update][target=daily-pixel-panel] .daily-pixel-panel__state--ready", 0
    assert_select "turbo-stream[action=replace][target=daily-pixel-capsule] #daily-pixel-capsule a[href=?]", booster_path(locale: :en, reserve: "special")
    %w[booster-daily packs-chip hub-menu-booster hub-showcase-actions].each { assert_select "turbo-stream[action=replace][target=#{it}]" }
    assert_select "turbo-stream[action=append][target=toasts]", /A Pixel capsule joins your special capsules\./
  end

  test "the page form collects, then a second click is refused and creates nothing" do
    win

    collect
    assert_redirected_to daily_pixel_path(locale: :en)
    assert_equal "A Pixel capsule joins your special capsules.", flash[:notice]
    collect

    assert_equal "No Pixel capsule is waiting for you.", flash[:alert]
    assert_equal 1, capsule_count
  end

  test "French copy on a refusal" do
    collect(locale: :fr)

    assert_equal "Aucune capsule Pixel ne vous attend.", flash[:alert]
  end

  test "a visitor cannot collect" do
    win
    reset!
    collect

    assert_includes [ 302, 303, 401 ], response.status
    assert_equal 0, capsule_count
  end

  test "more than 5 collections a minute by one player are sent back with their own message" do
    with_counting_rate_limit(DailyPixelCapsulesController) do
      6.times { post daily_pixel_capsule_path(locale: :en) }
    end

    assert_redirected_to daily_pixel_path(locale: :en)
    assert_equal I18n.t("daily_pixel_capsules.create.throttled", locale: :en), flash[:alert]
  end

  test "the hub panel and the screen offer the button only until the capsule is collected" do
    win

    travel_to(NOW) { get daily_pixel_panel_path(locale: :en), headers: { "Turbo-Frame" => "daily-pixel-panel" } }
    assert_select ".daily-pixel-panel__state--ready", "Capsule ready"
    assert_select ".daily-pixel-panel__capsule form button", "Collect"

    collect
    travel_to(NOW) { get daily_pixel_panel_path(locale: :en), headers: { "Turbo-Frame" => "daily-pixel-panel" } }
    assert_select ".daily-pixel-panel__state--ready", 0
    assert_select ".daily-pixel-panel__capsule form", 0
  end
end
