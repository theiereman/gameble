require "test_helper"
require_relative "../support/catalog_seeds"
require_relative "../support/share_image_art"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/card_seasons"
require_relative "../../app/domains/catalog/test/support/catalog_cards"
require_relative "../../app/domains/catalog/test/support/pixel_step_records"
require_relative "../../app/domains/game/test/support/daily_pixel_records"

class HubDailyPixelPanelTest < ActionDispatch::IntegrationTest
  include CatalogSeeds
  include ShareImageArt
  include SteamSignIn
  include CardSeasons
  include CatalogCards
  include PixelStepRecords
  include DailyPixelRecords

  NOW = Time.utc(2026, 12, 15, 9, 0)

  setup do
    @player = accounts_players(:player)
    @titles = %w[alpha-game beta-game gamma-game delta-game epsilon-game zeta-game]
    @titles.each { game_in_season!(season_id: catalog_seasons(:one).id, slug: it, title: it.titleize, french_title: it.titleize) }
    @puzzle = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!
    sides = Catalog::PixelSteps::STEPS.to_a
    Catalog::StorePixelSteps.new.call(card_season_id: @puzzle.card_season_id, pngs: sides.map { tiny_png(width: it, height: it) }, sides:).value!
    sign_in(@player)
  end

  def answer_view = Catalog::CardViews.call([ @puzzle.card_season_id ], locale: "en").fetch(@puzzle.card_season_id)

  def answer_card_slug = answer_view.id

  def wrong_slugs = @titles - [ answer_card_slug ]

  def answer(slug)
    travel_to(NOW) { Game::DailyPixel::Answer.new.call(player: @player, puzzle_token: @puzzle.token, slug:, season_number: answer_view.season_number, now: NOW).value! }
  end

  def miss(count) = wrong_slugs.first(count).each { answer(it) }

  def hub(locale) = travel_to(NOW) { get home_path(locale:) }

  def panel_selector = ".hub__aside section.daily-pixel-panel"

  test "not started: the panel links to the puzzle with Jouer and no square" do
    hub(:fr)

    assert_response :success
    assert_select panel_selector do
      assert_select ".panel.hub-linked h2 a.hub-linked__link[href=?][data-controller=daily-pixel-opener]", daily_pixel_path(locale: :fr), "Daily Pixel"
      assert_select ".daily-pixel-panel__state", "Jouer"
      assert_select ".daily-pixel__square", 0
      assert_select "dialog#daily-pixel-modal"
    end
  end

  test "in progress: the attempt number and the missed squares, in English" do
    miss(2)

    hub(:en)

    assert_select panel_selector do
      assert_select ".daily-pixel-panel__state", "Attempt 3/5"
      assert_select ".daily-pixel__square--miss", 2
      assert_select ".daily-pixel__square--hit", 0
    end
  end

  test "in progress in French" do
    miss(1)

    hub(:fr)

    assert_select "#{panel_selector} .daily-pixel-panel__state", "Essai 2/5"
  end

  test "found: the squares and the score, nothing that names the game" do
    miss(2)
    answer(answer_card_slug)

    hub(:fr)

    assert_select panel_selector do
      assert_select ".daily-pixel__square--miss", 2
      assert_select ".daily-pixel__square--hit", 1
      assert_select ".daily-pixel-panel__state", "3/5"
      assert_select "a.hub-linked__link[href=?]", daily_pixel_path(locale: :fr)
      assert_select "img", 0
    end
    section = css_select(panel_selector).first.to_s
    assert_not_includes section, answer_view.title
    assert_not_includes section, "%"
  end

  test "failed: five squares and the cross score, in English" do
    wrong_slugs.first(5).each { answer(it) }

    hub(:en)

    assert_select panel_selector do
      assert_select ".daily-pixel__square--miss", 5
      assert_select ".daily-pixel-panel__state", "✕/5"
    end
  end

  test "not ready: the panel says the puzzle is coming, with no link and no modal" do
    delete_pixel_steps!

    hub(:fr)

    assert_response :success
    assert_select panel_selector do
      assert_select ".daily-pixel-panel__state", "Le puzzle du jour arrive."
      assert_select "a", 0
      assert_select "dialog", 0
    end
  end

  test "a visitor sees no panel" do
    visitor = open_session
    travel_to(NOW) { visitor.get home_path(locale: :fr) }

    assert_empty Nokogiri::HTML(visitor.response.body).css("section.daily-pixel-panel")
  end

  test "the hub writes nothing and enqueues nothing" do
    miss(1)

    assert_no_difference -> { daily_pixel_attempt_count(@player) + daily_pixel_play_count } do
      assert_no_enqueued_jobs { hub(:fr) }
    end
  end
end
