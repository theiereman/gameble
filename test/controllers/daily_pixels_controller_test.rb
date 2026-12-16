require "test_helper"
require_relative "../support/catalog_seeds"
require_relative "../support/share_image_art"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/card_seasons"
require_relative "../../app/domains/catalog/test/support/catalog_cards"
require_relative "../../app/domains/catalog/test/support/pixel_step_records"
require_relative "../../app/domains/game/test/support/daily_pixel_records"
require_relative "../../app/domains/accounts/test/support/last_seen_jobs"

class DailyPixelsControllerTest < ActionDispatch::IntegrationTest
  include CatalogSeeds
  include ShareImageArt
  include SteamSignIn
  include CardSeasons
  include CatalogCards
  include PixelStepRecords
  include DailyPixelRecords
  include LastSeenJobs

  # 10:00 in Paris, step 3.
  NOW = Time.utc(2026, 12, 15, 9, 0)

  setup do
    @player = accounts_players(:player)
    %w[alpha-game beta-game gamma-game].each { game_in_season!(season_id: catalog_seasons(:one).id, slug: it, title: it.titleize, french_title: it.titleize) }
    @puzzle = Game::DailyPixel::Draw.new(random: Random.new(1)).call(date: NOW.to_date).value!
    @tokens = store_pixel_steps!(@puzzle.card_season_id)
  end

  def image_path_of(step, puzzle_token: @puzzle.token) = daily_pixel_image_path(puzzle_token:, token: @tokens.fetch(step), locale: nil)

  # The site's policy allows Steam's image hosts for every page, so only the body is checked for the host name.
  def hidden_words
    card = Catalog::CardViews.call([ @puzzle.card_season_id ], locale: "en").fetch(@puzzle.card_season_id)
    [ card.id, card.title, card.image_url, "src:", "appid", "library_600x900" ]
  end

  test "the page shows the image of the current step under its token, with no word that names the game" do
    sign_in(@player)

    travel_to(NOW) { get daily_pixel_path(locale: :en) }

    assert_response :success
    assert_select "img.daily-pixel__image[src=?]", image_path_of(3)
    assert_select "img", count: 1
    assert_equal 1, response.body.scan(%r{/daily-pixel/[1-9A-HJ-NP-Za-km-z]{24}/}).size
    (@tokens.values - [ @tokens.fetch(3) ]).each { assert_not_includes response.body, it }
    assert_not_includes response.body, "steamstatic"
    hidden_words.each do |word|
      assert_not_includes response.body, word
      assert_not_includes response.headers.to_a.flatten.join(" "), word
    end
  end

  test "the board frame carries the puzzle token and the unfinished state for the open screen to compare" do
    sign_in(@player)

    travel_to(NOW) { get daily_pixel_path(locale: :en), headers: { "Turbo-Frame" => "daily-pixel-board" } }

    assert_select "turbo-frame#daily-pixel-board span[data-puzzle][data-finished=false]"
    assert_select "[data-daily-pixel-snapshot-puzzle-value=?]", css_select("[data-puzzle]").first["data-puzzle"]
  end

  test "a finished game still answers with a board frame holding the puzzle token and the finished state" do
    sign_in(@player)
    daily_pixel_play!(@puzzle, @player, attempts: 5, found: false)

    travel_to(NOW) { get daily_pixel_path(locale: :en), headers: { "Turbo-Frame" => "daily-pixel-board" } }

    assert_select "turbo-frame#daily-pixel-board span[data-puzzle][data-finished=true]"
    assert_select "turbo-frame#daily-pixel-board img", 0
  end

  test "the capsule gauge shows what is left of its value, and a wrong answer takes a quarter of the full value off" do
    sign_in(@player)

    page(:en)

    assert_select ".daily-pixel__gauge[aria-label=?]", "Capsule value, 78%"
    assert_select ".daily-pixel__gauge-segment--filled", 16
    assert_select ".daily-pixel__gauge-segment", 20

    answer!(wrong_slugs.first)
    page(:fr)

    assert_select ".daily-pixel__gauge[aria-label=?]", "Valeur de la capsule, 53 %"
    assert_select ".daily-pixel__gauge-segment--filled", 11
  end

  test "the page changes its image at the next step boundary" do
    sign_in(@player)

    travel_to(NOW + 1.hour) { get daily_pixel_path(locale: :en) }

    assert_select "img[src=?]", image_path_of(4)
  end

  test "before the steps are stored, the page says the puzzle is coming, in French too" do
    delete_pixel_steps!
    sign_in(@player)

    travel_to(NOW) { get daily_pixel_path(locale: :fr) }

    assert_response :success
    assert_select "img.daily-pixel__image", count: 0
    assert_select "p", text: "Le puzzle du jour arrive."
  end

  test "a visitor is sent away from the page and from the image" do
    travel_to(NOW) do
      get daily_pixel_path(locale: :en)
      assert_redirected_to home_path(locale: :en)

      get image_path_of(3)
      assert_includes [ 302, 303, 401 ], response.status
    end
  end

  test "the current step's image is a PNG cached privately until the next boundary, with no word that names the game" do
    sign_in(@player)

    travel_to(NOW) { get image_path_of(3) }

    assert_response :success
    assert_equal "image/png", response.media_type
    assert_equal [ "pngload_buffer", 3, 3 ], png_size(response.body)
    assert_equal "max-age=3600, private", response.headers["Cache-Control"]
    assert_match(/\Anoindex/, response.headers["X-Robots-Tag"])
    hidden_words.each { assert_not_includes response.headers.to_a.flatten.join(" "), it }
  end

  test "an earlier step stays served, and a step above the current one is a 404 that is never cached" do
    sign_in(@player)

    travel_to(NOW) do
      get image_path_of(1)
      assert_response :success

      get image_path_of(4)
      assert_response :not_found
      assert_equal "no-store", response.headers["Cache-Control"]

      get image_path_of(9)
      assert_response :not_found
    end
    travel_to(Time.utc(2026, 12, 15, 20, 0)) do
      get image_path_of(9)
      assert_response :success
    end
  end

  test "another day's puzzle and an unknown token are a 404" do
    sign_in(@player)

    travel_to(NOW + 1.day) do
      get image_path_of(1)
      assert_response :not_found
    end
    travel_to(NOW) do
      get image_path_of(1, puzzle_token: "y" * 24)
      assert_response :not_found
      get daily_pixel_image_path(puzzle_token: @puzzle.token, token: "z" * 24, locale: nil)
      assert_response :not_found
    end
  end

  test "the page and the image write nothing and enqueue nothing" do
    sign_in(@player)

    assert_no_difference [ -> { daily_pixel_puzzle_count }, -> { pixel_step_count }, "ActiveStorage::Blob.count" ] do
      travel_to(NOW) do
        get daily_pixel_path(locale: :en)
        get image_path_of(3)
      end
    end
  end

  def answer!(slug) = Game::DailyPixel::Answer.new.call(player: @player, puzzle_token: @puzzle.token, slug:, season_number: 1, now: NOW).value!
  def answer_card = Catalog::CardViews.call([ @puzzle.card_season_id ], locale: "en").fetch(@puzzle.card_season_id)
  def wrong_slugs = Catalog::CardViews.call(card_season_ids(catalog_seasons(:one).id), locale: "en").values.map(&:id) - [ answer_card.id ]
  def page(locale) = travel_to(NOW) { get daily_pixel_path(locale:) }

  test "a game in play shows no share and no numbers anywhere in the page" do
    sign_in(@player)
    answer!(wrong_slugs.first)

    page(:en)

    assert_select ".daily-pixel__share", 0
    assert_select ".daily-pixel__numbers", 0
    assert_select "textarea", 0
    assert_select "progress", 0
  end

  test "a find at the third attempt offers squares, the share text and the day's numbers" do
    sign_in(@player)
    wrong_slugs.first(2).each { answer!(it) }
    answer!(answer_card.id)

    page(:en)

    assert_select ".daily-pixel__squares .daily-pixel__square", 5
    assert_select ".daily-pixel__squares .daily-pixel__square--miss", 2
    assert_select ".daily-pixel__squares .daily-pixel__square--hit", 1
    assert_select "textarea.daily-pixel__share-text", text: "Gameble — Daily Pixel — 12/15/2026\n🟧🟧🟩⬛⬛\n3/5 · 10:00\n#{daily_pixel_url(locale: :en)}"
    assert_select "[data-controller=share] button[data-action=?]", "share#copy"
    assert_select ".daily-pixel__numbers-players", "1 player"
    assert_select ".daily-pixel__number", 6
    assert_select ".daily-pixel__number--own .daily-pixel__number-label", "3"
    assert_select ".daily-pixel__number--own .daily-pixel__number-count", "1"
    assert_select ".daily-pixel__number-bar[style]", 0
  end

  test "a failure reads X/5, marks the failed row, and the French page carries French copy" do
    sign_in(@player)
    wrong_slugs.first(5).each { answer!(it) }

    page(:fr)

    assert_select "textarea.daily-pixel__share-text", text: "Gameble — Daily Pixel — 15/12/2026\n🟧🟧🟧🟧🟧\n✕/5\n#{daily_pixel_url(locale: :fr)}"
    assert_select ".daily-pixel__number--own .daily-pixel__number-label", "✕"
    assert_select ".daily-pixel__numbers-players", "1 joueur"
    assert_select "button", text: "Copier le résultat"
    assert_select ".daily-pixel__label", text: "La communauté aujourd'hui"
  end

  test "the French share text carries the Paris time of the find" do
    sign_in(@player)
    answer!(answer_card.id)

    page(:fr)

    assert_select "textarea.daily-pixel__share-text", text: "Gameble — Daily Pixel — 15/12/2026\n🟩⬛⬛⬛⬛\n1/5 · 10 h 00\n#{daily_pixel_url(locale: :fr)}"
  end

  test "the share text and the numbers name nothing of the game, its cover or the capsule" do
    sign_in(@player)
    answer!(answer_card.id)

    page(:en)

    shared = css_select("textarea.daily-pixel__share-text").first.text
    [ answer_card.title, answer_card.publisher, answer_card.image_url, "apsule", "appid" ].compact_blank.each { assert_not_includes shared, it }
    assert_equal 4, shared.lines.size
    assert_includes shared.lines.third, "1/5 · 10:00"
    assert_select ".daily-pixel__numbers-list", text: /\A[\d✕\sYour result]*\z/
  end

  test "other days and other players are counted apart, and no identity appears" do
    sign_in(@player)
    other = accounts_players(:moderator)
    daily_pixel_play!(@puzzle, other, attempts: 2, found: true)
    yesterday = Game::DailyPixel::Draw.new.call(date: NOW.to_date - 1).value!
    daily_pixel_play!(yesterday, other, attempts: 1, found: true)
    answer!(answer_card.id)

    page(:en)

    assert_select ".daily-pixel__numbers-players", "2 players"
    counts = css_select(".daily-pixel__number-count").map(&:text)
    assert_equal %w[1 1 0 0 0 0], counts
    assert_not_includes response.body, other.token
  end

  test "the page writes nothing when it shows the end" do
    sign_in(@player)
    answer!(answer_card.id)

    assert_no_difference [ -> { daily_pixel_play_count } ] do
      page(:en)
    end
  end
end
