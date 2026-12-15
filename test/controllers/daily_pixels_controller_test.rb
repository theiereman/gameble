require "test_helper"
require_relative "../support/catalog_seeds"
require_relative "../support/share_image_art"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/pixel_step_records"
require_relative "../../app/domains/game/test/support/daily_pixel_records"
require_relative "../../app/domains/accounts/test/support/last_seen_jobs"

# The daily puzzle's page and images: a signed-in player sees the image of the step the Paris clock allows, by token,
# and nothing that names the game; a step the clock has not reached, another day's puzzle or an unknown token is a 404
# that is never cached; the image is cached until the step changes.
class DailyPixelsControllerTest < ActionDispatch::IntegrationTest
  include CatalogSeeds
  include ShareImageArt
  include SteamSignIn
  include PixelStepRecords
  include DailyPixelRecords
  include LastSeenJobs

  # 10:00 in Paris, step 3.
  NOW = Time.utc(2026, 12, 15, 9, 0)

  setup do
    @player = accounts_players(:player)
    @puzzle = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!
    sides = Catalog::PixelSteps::STEPS.to_a
    @tokens = Catalog::StorePixelSteps.new.call(card_season_id: @puzzle.card_season_id, pngs: sides.map { tiny_png(width: it, height: it) }, sides:).value!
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
end
