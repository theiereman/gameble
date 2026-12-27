require "test_helper"
require_relative "../support/catalog_seeds"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/card_seasons"
require_relative "../../app/domains/catalog/test/support/catalog_cards"
require_relative "../../app/domains/catalog/test/support/pixel_step_records"
require_relative "../../app/domains/game/test/support/daily_pixel_records"

class HubDailyPixelPanelTest < ActionDispatch::IntegrationTest
  include CatalogSeeds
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
    @puzzle = Game::DailyPixel::Draw.new(random: Random.new(1)).call(date: NOW.to_date).value!
    store_pixel_steps!(@puzzle.card_season_id)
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

  def panel_selector = ".hub__pixel section.daily-pixel-panel"

  def current_frame = travel_to(NOW) { Game::DailyPixel::Current.call }

  def assert_cover_thumbnail(selector, alt)
    frame = current_frame
    assert_select "#{selector} img.daily-pixel-panel__image[src=?][alt=?]", daily_pixel_image_path(puzzle_token: frame.token, token: frame.step_token, locale: nil), alt
    section = css_select(selector).first.to_s
    [ answer_view.title, answer_card_slug, @puzzle.card_season_id.to_s ].each { assert_not_includes section, it }
  end

  test "not started: the panel links to the puzzle with Jouer and no square" do
    hub(:fr)

    assert_response :success
    assert_select panel_selector do
      assert_select ".panel.hub-linked h2 a.hub-linked__link[href=?][data-controller=daily-pixel-opener]", daily_pixel_path(locale: :fr), "Daily Pixel"
      assert_select ".daily-pixel-panel__state", "Jouer"
      assert_select ".daily-pixel__square", 0
      assert_select ".daily-pixel-panel__reward-title", "Récompense actuelle"
      assert_select ".daily-pixel-panel__odds .daily-pixel-panel__rarity", "Légendaire"
      assert_select ".daily-pixel-panel__note", "Plus nette à 11 h."
      assert_select ".daily-pixel-panel__next-puzzle", 0
    end
    assert_cover_thumbnail panel_selector, "Jaquette du jour, netteté 3 sur 9"
    assert_select "turbo-frame#daily-pixel-panel[data-controller=daily-pixel-panel][data-daily-pixel-panel-url-value=?] section.daily-pixel-panel", daily_pixel_panel_path(locale: :fr)
    assert_select "dialog#daily-pixel-modal"
    assert_html_fixture "daily_pixel_hub_panel", "turbo-frame#daily-pixel-panel"
    assert_select "turbo-frame#daily-pixel-panel dialog", 0
  end

  test "in progress: the attempt number, no square, in English" do
    miss(2)

    hub(:en)

    assert_select panel_selector do
      assert_select ".daily-pixel-panel__state", "Attempt 3/5"
      assert_select ".daily-pixel__square", 0
      assert_select ".daily-pixel-panel__odds .daily-pixel-panel__rarity", "Legendary"
      assert_select ".daily-pixel-panel__note", "Sharper at 11:00."
      assert_select ".daily-pixel-panel__next-puzzle", 0
      assert_select ".daily-pixel-panel__capsule", 0
    end
    assert_cover_thumbnail panel_selector, "Today's cover, sharpness 3 of 9"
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
      assert_select ".daily-pixel__square", 5
      assert_select ".daily-pixel__square:not(.daily-pixel__square--hit):not(.daily-pixel__square--miss)", 2
      assert_select ".daily-pixel-panel__next-label", "Prochain puzzle"
      assert_select ".daily-pixel-panel__next-time", "dans 15 h 00"
      assert_select "a.hub-linked__link[href=?]", daily_pixel_path(locale: :fr)
      assert_select "img", 0
      assert_select ".daily-pixel-panel__state--ready", "Capsule prête"
      assert_select ".daily-pixel-panel__frame--ready"
      assert_select ".daily-pixel-panel__body .daily-pixel__squares + form[action=?][method=post] button[aria-label=?]",
        daily_pixel_capsule_path(locale: :fr), "Récupérer la capsule Pixel", text: "Récupérer"
      assert_select ".daily-pixel-panel__capsule-name", 0
      assert_select ".daily-pixel-panel__note", 0
      assert_select ".daily-pixel-panel__odds", 0
    end
    section = css_select(panel_selector).first.to_s
    assert_not_includes section, answer_view.title
    assert_not_includes section, "%"
  end

  test "found and collected: the capsule is named beside the squares, with no note, no button and no ready state" do
    miss(1)
    answer(answer_card_slug)
    travel_to(NOW) { Game::DailyPixel::CollectCapsule.new.call(player: @player, now: NOW).value! }

    hub(:fr)

    assert_select panel_selector do
      assert_select ".daily-pixel-panel__state--ready", 0
      assert_select ".daily-pixel-panel__state", "2/5 · 10 h 00"
      assert_select ".daily-pixel-panel__frame--ready", 0
      assert_select ".daily-pixel-panel__body .daily-pixel__squares + .daily-pixel-panel__capsule-name", "Capsule Pixel gagnée"
      assert_select ".daily-pixel-panel__note", 0
      assert_select "button", 0
    end
  end

  test "a capsule won on an earlier day and never collected is offered beside today's puzzle until it is collected" do
    yesterday = Game::DailyPixel::Draw.new(random: Random.new(2)).call(date: NOW.to_date - 1).value!
    daily_pixel_play!(yesterday, @player, attempts: 1, found: true).update!(capsule_odds: { "5" => 10_000 })

    hub(:fr)
    assert_select "#{panel_selector} .daily-pixel-panel__state", "Jouer"
    assert_select "#{panel_selector} .daily-pixel-panel__capsule--earlier" do
      assert_select ".daily-pixel-panel__capsule-name", "Capsule d'un jour précédent"
      assert_select "form[action=?][method=post] button", daily_pixel_capsule_path(locale: :fr), "Récupérer"
    end

    travel_to(NOW) { post daily_pixel_capsule_path(locale: :fr) }
    hub(:fr)
    assert_select "#{panel_selector} .daily-pixel-panel__capsule--earlier", 0
  end

  test "failed: five squares and the consolation capsule to collect, in English" do
    wrong_slugs.first(5).each { answer(it) }

    hub(:en)

    assert_select panel_selector do
      assert_select ".daily-pixel__square--miss", 5
      assert_select ".daily-pixel-panel__state", "Capsule ready"
      assert_select ".daily-pixel-panel__body .daily-pixel__squares + form[action=?] button[aria-label=?]",
        daily_pixel_capsule_path(locale: :en), "Collect the consolation capsule", text: "Collect"
      assert_select ".daily-pixel-panel__capsule-name", 0
      assert_select ".daily-pixel-panel__next-label", "Next puzzle"
      assert_select ".daily-pixel-panel__next-time", "in 15:00"
      assert_select "img", 0
    end
  end

  test "failed and collected: the cross score and the consolation capsule named beside the squares" do
    wrong_slugs.first(5).each { answer(it) }
    hub(:fr)
    assert_select "#{panel_selector} button[aria-label=?]", "Récupérer la capsule de consolation", text: "Récupérer"

    travel_to(NOW) { Game::DailyPixel::CollectCapsule.new.call(player: @player, now: NOW).value! }
    hub(:fr)

    assert_select panel_selector do
      assert_select ".daily-pixel-panel__state", "✕/5"
      assert_select ".daily-pixel-panel__body .daily-pixel__squares + .daily-pixel-panel__capsule-name", "Capsule de consolation"
      assert_select "button", 0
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

  test "before the launch date the panel promises the new mission for tomorrow" do
    original = Rails.configuration.x.daily_pixel.launch_on
    Rails.configuration.x.daily_pixel.launch_on = Time.current.utc.to_date + 1
    delete_pixel_steps!

    hub(:fr)

    assert_select panel_selector do
      assert_select ".daily-pixel-panel__state", "La Confrérie vous affectera dès demain votre nouvelle mission du jour, et vous remercie de votre patience."
      assert_select "a", 0
    end
  ensure
    Rails.configuration.x.daily_pixel.launch_on = original
  end

  test "a visitor sees no panel" do
    visitor = open_session
    travel_to(NOW) { visitor.get home_path(locale: :fr) }

    assert_empty Nokogiri::HTML(visitor.response.body).css("section.daily-pixel-panel")
  end

  def panel(locale) = travel_to(NOW) { get daily_pixel_panel_path(locale:), headers: { "Turbo-Frame" => "daily-pixel-panel" } }

  test "the panel endpoint renders the current state alone in its frame, and follows the answers" do
    panel(:en)

    assert_response :success
    assert_select "turbo-frame#daily-pixel-panel section.daily-pixel-panel .daily-pixel-panel__state", "Play"
    assert_select "nav", 0
    assert_select "dialog", 0

    miss(2)
    panel(:fr)

    assert_select "turbo-frame#daily-pixel-panel .daily-pixel-panel__state", "Essai 3/5"
    assert_select "turbo-frame#daily-pixel-panel .daily-pixel__square", 0
    assert_select "a.hub-linked__link[data-turbo-frame=_top]"
  end

  test "the panel endpoint says the puzzle is coming before the steps are stored" do
    delete_pixel_steps!

    panel(:fr)

    assert_select "turbo-frame#daily-pixel-panel .daily-pixel-panel__state", "Le puzzle du jour arrive."
  end

  test "the panel endpoint refuses a visitor" do
    visitor = open_session
    travel_to(NOW) { visitor.get daily_pixel_panel_path(locale: :fr) }
    assert_equal home_path(locale: :fr), URI(visitor.response.location).path
  end
end
