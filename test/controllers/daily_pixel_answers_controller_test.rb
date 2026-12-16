require "test_helper"
require_relative "../support/catalog_seeds"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/card_seasons"
require_relative "../../app/domains/catalog/test/support/catalog_cards"
require_relative "../../app/domains/catalog/test/support/pixel_step_records"
require_relative "../../app/domains/game/test/support/daily_pixel_records"

class DailyPixelAnswersControllerTest < ActionDispatch::IntegrationTest
  include CatalogSeeds
  include CardSeasons
  include CatalogCards
  include PixelStepRecords
  include SteamSignIn
  include DailyPixelRecords

  NOW = Time.utc(2026, 12, 15, 9, 0)

  setup do
    @player = accounts_players(:player)
    game_in_season!(season_id: catalog_seasons(:one).id, slug: "extra-game", title: "Extra Game", french_title: "Jeu en plus")
    @puzzle = Game::DailyPixel::Draw.new(random: Random.new(1)).call(date: NOW.to_date).value!
    store_pixel_steps!(@puzzle.card_season_id)
    @card = Catalog::CardViews.call([ @puzzle.card_season_id ], locale: "en").fetch(@puzzle.card_season_id)
    sign_in(@player)
  end

  def at_now(&) = Time.current == NOW ? yield : travel_to(NOW, &)
  def suggestions(query, locale: :en) = at_now { get(daily_pixel_search_path(locale:, q: query), headers: { "Turbo-Frame" => "daily-pixel-suggestions" }) }
  def pick(slug, season: 1, locale: :en) = post(daily_pixel_answers_path(locale:), params: { puzzle: @puzzle.token, slug:, season: })
  def wrong_slug = (%w[tin-soldier green-hills blue-depths extra-game] - [ @card.id ]).first
  def shown(share) = ActiveSupport::NumberHelper.number_to_percentage(share, precision: share < 1 ? 2 : (share < 10 ? 1 : 0))
  def legendary_weight(misses) = Game::DailyPixel::Reward.call(date: NOW.to_date, misses:, now: NOW).first.weight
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

  test "a search lists up to three matches, each a button that posts the answer" do
    suggestions("or")

    assert_response :success
    assert_select "[data-daily-pixel-search-summary]"
    assert_select "form[action=?]", daily_pixel_answers_path(locale: :en)
    assert_select "button.daily-pixel__pick", maximum: 3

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
    at_now { follow_redirect! }

    assert_select "li.daily-pixel__attempt--miss", 1
    assert_select "li.daily-pixel__attempt--open", 4
    assert_select "li.daily-pixel__attempt--miss .daily-pixel__attempt-text", text: /\A✕ /
    assert_select "input#daily-pixel-field"
    [ @card.title, @card.image_url, "steamstatic", "appid" ].each { assert_not_includes response.body, it }

    page
    assert_select "li.daily-pixel__attempt--miss", 1
  end

  test "the right game reveals the game and its cover and closes the search" do
    travel_to(NOW) { pick(@card.id, season: @card.season_number) }
    at_now { follow_redirect! }

    assert_select "li.daily-pixel__attempt", 0
    assert_select "img.daily-pixel__cover[src=?]", @card.image_url
    assert_select ".daily-pixel__title", @card.title
    assert_select ".daily-pixel__result", "Found! · 1/5 · 10:00"
    assert_select ".daily-pixel__count", "Found · 1/5"
    assert_select "input#daily-pixel-field", 0
    assert_select "img.daily-pixel__image", 0
    assert_select ".daily-pixel__odds", 0
  end

  test "the end of a found game shows the capsule with the Legendary odds it was drawn at, and nothing of it before" do
    page
    assert_select ".daily-pixel__capsule", 0
    assert_select ".daily-pixel__cover", 0
    assert_select ".daily-pixel__studio", 0

    travel_to(NOW) { pick(@card.id, season: @card.season_number) }
    page

    legendary = legendary_weight(0)
    assert_select ".daily-pixel__capsule .daily-pixel__capsule-name", "Pixel capsule · 3 cards"
    assert_select ".daily-pixel__capsule-odds", "Drawn at the odds of your answer: #{shown(legendary / 100.0)} Legendary per card."
    assert_select "#daily-pixel-capsule form[action=?][method=post] button", daily_pixel_capsule_path(locale: :en), "Collect"
    assert_select ".daily-pixel__result-block a[href=?]", booster_path(locale: :en, reserve: "special"), 0
    assert_select ".daily-pixel__studio"

    travel_to(NOW) { Game::DailyPixel::CollectCapsule.new.call(player: @player, now: NOW).value! }
    page

    assert_select "#daily-pixel-capsule form", 0
    assert_select "#daily-pixel-capsule a[href=?]", booster_path(locale: :en, reserve: "special"), "Open the capsule"
  end

  test "the odds of the capsule keep the misses before the find" do
    slug = wrong_slug
    travel_to(NOW) do
      pick(slug)
      pick(@card.id, season: @card.season_number)
    end
    page

    legendary = legendary_weight(1)
    assert_select ".daily-pixel__capsule-odds", /#{Regexp.escape(shown(legendary / 100.0))}/
    assert_select ".daily-pixel__result", /\AFound! · 2\/5/
  end

  test "a failed game shows the result, the game and a consolation capsule to collect" do
    slugs = %w[tin-soldier green-hills blue-depths extra-game portal golden-crown].reject { it == @card.id }.first(5)
    travel_to(NOW) { slugs.each { pick(it) } }
    page

    assert_select ".daily-pixel__result", "Missed · ✕/5"
    assert_select ".daily-pixel__count", "Missed · ✕/5"
    assert_select ".daily-pixel__title", @card.title
    assert_select "#daily-pixel-capsule .daily-pixel__capsule-odds", /the Brotherhood lets no member leave empty-handed/
    assert_select "#daily-pixel-capsule form[action=?]", daily_pixel_capsule_path(locale: :en)
  end

  test "the page holds the head, the clock lines and the five odds at the gauge now, three lines free after two misses" do
    slugs = %w[tin-soldier green-hills blue-depths extra-game portal golden-crown].reject { it == @card.id }.first(2)
    travel_to(NOW) { slugs.each { pick(it) } }
    page

    assert_select ".daily-pixel__kicker", "Daily Pixel · 12/15/2026"
    assert_select ".daily-pixel__count", "Attempt 3/5"
    assert_select ".daily-pixel__now", "It is 10:00 · sharpness 3/9"
    assert_select ".daily-pixel__next", "Sharper at 11:00"
    assert_select "li.daily-pixel__attempt--open", 3
    assert_select ".daily-pixel__odd", 5
    assert_equal %w[legendary epic rare uncommon common], css_select(".daily-pixel__odd").map { it["data-rarity"] }
    assert_select ".daily-pixel__odd[data-rarity=legendary] .daily-pixel__figure[data-daily-pixel-figure-text-value=?]", format("%.2f", legendary_weight(2) / 100.0).rjust(5, "0")
    assert_select ".daily-pixel__odd[data-rarity=legendary] .daily-pixel__rarity", "Legendary"
    assert_select "button.help-button[data-tip=?]", "The capsule is worth its full value until 7:00, loses value until 21:00, and loses another quarter with each wrong answer. The bar shows what is left, and the odds below follow it."
    assert_select "[data-controller=daily-pixel-snapshot][data-daily-pixel-snapshot-misses-value=?]", "2"
  end

  test "the odds fall with the clock and the clock lines follow in French" do
    travel_to(NOW + 4.hours) { get daily_pixel_path(locale: :fr) }

    assert_select ".daily-pixel__now", "Il est 14 h 00 · netteté 5/9"
    assert_select ".daily-pixel__next", "Plus nette à 15 h"
    assert_select ".daily-pixel__count", "Essai 1/5"
    assert_select ".daily-pixel__kicker", "Daily Pixel · 15/12/2026"
    assert_select ".daily-pixel__odd[data-rarity=uncommon] .daily-pixel__rarity", "Peu com."
  end

  test "the clock line says the image sharpens before 7:00 and is sharp after the last step" do
    travel_to(Time.utc(2026, 12, 15, 5, 0)) { get daily_pixel_path(locale: :en) }
    assert_select ".daily-pixel__next", "The image sharpens from 7:00"

    travel_to(Time.utc(2026, 12, 15, 20, 30)) { get daily_pixel_path(locale: :en) }
    assert_select ".daily-pixel__next", "Sharp image"
  end

  test "a frame request carries the frame the screen loads into, the refusal in its language, and nothing of the page around it" do
    travel_to(NOW) do
      pick("extra-game")
      pick("extra-game", locale: :fr)
      get daily_pixel_path(locale: :fr), headers: { "Turbo-Frame" => "daily-pixel" }
    end

    assert_select "turbo-frame#daily-pixel"
    assert_select "turbo-frame#daily-pixel-board"
    assert_select "nav", 0
    assert_select ".daily-pixel__refusal", "Vous avez déjà tenté ce jeu."
  end

  test "the screen before and after a miss, the browser tests are mounted on" do
    travel_to(NOW) { pick(wrong_slug) }
    page
    assert_html_fixture "daily_pixel_screen_one_miss", "section.daily-pixel"

    second = (%w[tin-soldier green-hills blue-depths extra-game] - [ @card.id, wrong_slug ]).first
    travel_to(NOW) { pick(second) }
    page
    assert_html_fixture "daily_pixel_screen_two_misses", "section.daily-pixel"
  end

  test "the finished screen the browser tests are mounted on" do
    travel_to(NOW) { pick(@card.id, season: @card.season_number) }
    page
    assert_html_fixture "daily_pixel_screen_finished", "section.daily-pixel"
  end

  test "the board alone is a frame of its own, refreshed by the same address" do
    travel_to(NOW) { get daily_pixel_path(locale: :en), headers: { "Turbo-Frame" => "daily-pixel-board" } }

    assert_select "turbo-frame#daily-pixel-board .daily-pixel__odds"
    assert_select "turbo-frame#daily-pixel-board img.daily-pixel__image"
  end

  test "the fifth miss reveals the game as not found, in French too" do
    slugs = %w[tin-soldier green-hills blue-depths extra-game portal golden-crown].reject { it == @card.id }.first(5)
    travel_to(NOW) { slugs.each { pick(it) } }

    page(locale: :fr)

    assert_select "li.daily-pixel__attempt", 0
    assert_select ".daily-pixel__result", "Raté · ✕/5"
    assert_select "#daily-pixel-capsule .daily-pixel__capsule-odds", /la Confrérie ne laisse aucun membre repartir les mains vides/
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
