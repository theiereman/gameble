require "test_helper"
require_relative "../support/catalog_seeds"
require_relative "../support/share_image_art"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/card_seasons"
require_relative "../../app/domains/catalog/test/support/catalog_cards"
require_relative "../../app/domains/game/test/support/daily_pixel_records"

# Answering the daily puzzle from the page: the suggestions never offer a tried game, a pick posts the answer and
# redirects back to the page, the attempts survive a reload, and nothing names the game before the player's game ends.
class DailyPixelAnswersControllerTest < ActionDispatch::IntegrationTest
  include CatalogSeeds
  include CardSeasons
  include CatalogCards
  include ShareImageArt
  include SteamSignIn
  include DailyPixelRecords

  NOW = Time.utc(2026, 12, 15, 9, 0)

  setup do
    @player = accounts_players(:player)
    game_in_season!(season_id: catalog_seasons(:one).id, slug: "extra-game", title: "Extra Game", french_title: "Jeu en plus")
    @puzzle = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!
    sides = Catalog::PixelSteps::STEPS.to_a
    Catalog::StorePixelSteps.new.call(card_season_id: @puzzle.card_season_id, pngs: sides.map { tiny_png(width: it, height: it) }, sides:).value!
    @card = Catalog::CardViews.call([ @puzzle.card_season_id ], locale: "en").fetch(@puzzle.card_season_id)
    sign_in(@player)
  end

  def suggestions(query, locale: :en) = get(daily_pixel_search_path(locale:, q: query), headers: { "Turbo-Frame" => "daily-pixel-suggestions" })
  def pick(slug, season: 1, locale: :en) = post(daily_pixel_answers_path(locale:), params: { puzzle: @puzzle.token, slug:, season: })
  def wrong_slug = (%w[tin-soldier green-hills blue-depths extra-game] - [ @card.id ]).first
  def page(locale: :en) = travel_to(NOW) { get daily_pixel_path(locale:) }

  test "the page holds the field, five empty attempts and no word that names the game" do
    page

    assert_select "input#daily-pixel-field[name=q]"
    assert_select "turbo-frame#daily-pixel-suggestions"
    assert_select "li.daily-pixel__attempt", 5
    assert_select "li.daily-pixel__attempt--open", 5
    [ @card.title, @card.image_url, "steamstatic", "appid" ].each { assert_not_includes response.body, it }
  end

  test "the page and the suggestions the browser tests are mounted on" do
    page
    assert_html_fixture "daily_pixel_answer_field", ".daily-pixel__answer"

    suggestions("ol")
    assert_html_fixture "daily_pixel_suggestions", "turbo-frame#daily-pixel-suggestions"
  end

  test "a search lists up to six matches, each a button that posts the answer" do
    suggestions("or")

    assert_response :success
    assert_select "[data-daily-pixel-search-summary]"
    assert_select "form[action=?]", daily_pixel_answers_path(locale: :en)
    assert_select "button.daily-pixel__pick", maximum: 6

    suggestions("extra")
    assert_select "form input[name=slug][value=?]", "extra-game"
    assert_select "form input[name=season][value=?]", "1"
    assert_select "form input[name=puzzle][value=?]", @puzzle.token
  end

  test "a search of one character lists nothing, and the French titles are searched in French" do
    suggestions("e")
    assert_select "button.daily-pixel__pick", 0

    suggestions("jeu", locale: :fr)
    assert_select "button.daily-pixel__pick", text: /Jeu en plus/
    suggestions("jeu")
    assert_select "button.daily-pixel__pick", 0
  end

  test "a tried game is no longer offered, after a reload too" do
    travel_to(NOW) do
      pick("extra-game")
      assert_redirected_to daily_pixel_path(locale: :en)

      suggestions("extra")
      assert_select "button.daily-pixel__pick", 0
      assert_select ".daily-pixel__none"
    end
  end

  test "a miss shows its line on the page after the redirect and after a reload, the game still hidden" do
    slug = wrong_slug
    travel_to(NOW) { pick(slug) }
    follow_redirect!

    assert_select "li.daily-pixel__attempt--miss", 1
    assert_select "li.daily-pixel__attempt--open", 4
    assert_select "li.daily-pixel__attempt--miss .daily-pixel__mark", text: "✕"
    assert_select "input#daily-pixel-field"
    [ @card.title, @card.image_url, "steamstatic", "appid" ].each { assert_not_includes response.body, it }

    page
    assert_select "li.daily-pixel__attempt--miss", 1
  end

  test "the right game reveals the game and its cover and closes the search" do
    travel_to(NOW) { pick(@card.id, season: @card.season_number) }
    follow_redirect!

    assert_select "li.daily-pixel__attempt--hit .daily-pixel__mark", text: "✓"
    assert_select "img.daily-pixel__cover[src=?]", @card.image_url
    assert_select ".daily-pixel__title", @card.title
    assert_select ".daily-pixel__result", "Found in 1 attempt"
    assert_select "input#daily-pixel-field", 0
    assert_select "img.daily-pixel__image", 0
  end

  test "the fifth miss reveals the game as not found, in French too" do
    slugs = %w[tin-soldier green-hills blue-depths extra-game portal golden-crown].reject { it == @card.id }.first(5)
    travel_to(NOW) { slugs.each { pick(it) } }

    page(locale: :fr)

    assert_select "li.daily-pixel__attempt--miss", 5
    assert_select ".daily-pixel__result", "Pas trouvé. Le jeu était :"
    assert_select "img.daily-pixel__cover[src=?]", @card.image_url
    assert_select "input#daily-pixel-field", 0
  end

  test "a refused answer comes back to the page with the reason, in the player's language" do
    travel_to(NOW) do
      pick("extra-game")
      pick("extra-game", locale: :fr)
    end
    follow_redirect!

    assert_equal "Vous avez déjà tenté ce jeu.", flash[:alert]
    assert_equal 1, daily_pixel_attempt_count(@player)
  end

  test "an unknown game is refused without writing" do
    assert_no_difference -> { daily_pixel_play_count(@player) } do
      travel_to(NOW) { pick("no-such-game") }
    end
    assert_redirected_to daily_pixel_path(locale: :en)
    assert_equal "That game is not in the catalog.", flash[:alert]
  end

  test "a finished game is offered no suggestions" do
    travel_to(NOW) { pick(@card.id, season: @card.season_number) }

    suggestions("extra")

    assert_select "button.daily-pixel__pick", 0
  end

  test "the page and the search write nothing and enqueue nothing" do
    travel_to(NOW) { pick(wrong_slug) }

    assert_no_difference [ -> { daily_pixel_play_count }, -> { daily_pixel_attempt_count(@player) }, -> { Rails.configuration.event_store.read.count } ] do
      travel_to(NOW) do
        get daily_pixel_path(locale: :en)
        suggestions("extra")
      end
    end
  end

  test "a visitor is turned away from the search and the answer" do
    reset!

    get daily_pixel_search_path(locale: :en, q: "tin")
    assert_redirected_to home_path(locale: :en)

    post daily_pixel_answers_path(locale: :en), params: { puzzle: @puzzle.token, slug: "extra-game", season: 1 }
    assert_includes [ 302, 303, 401 ], response.status
    assert_equal 0, daily_pixel_play_count
  end
end
