require "application_system_test_case"
require_relative "../support/catalog_seeds"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/card_seasons"
require_relative "../../app/domains/catalog/test/support/catalog_cards"
require_relative "../../app/domains/catalog/test/support/pixel_step_records"

class DailyPixelTest < ApplicationSystemTestCase
  include CatalogSeeds
  include CardSeasons
  include CatalogCards
  include PixelStepRecords
  include SteamSignIn

  PHONE_SIZE = [ 390, 844 ].freeze
  DECOYS = [ "Zephyr Quest", "Xylo Tales" ].freeze

  setup do
    @player = accounts_players(:player)
    DECOYS.each { |title| game_in_season!(season_id: catalog_seasons(:one).id, slug: title.parameterize, title:) }
    puzzle = Game::DailyPixel::Draw.new.call(date: Time.current.utc.to_date).value!
    store_pixel_steps!(puzzle.card_season_id)
    @puzzle_card_season_id = puzzle.card_season_id
    mock_steam_sign_in(@player.steam_id)
  end

  def answer_title(locale) = Catalog::CardViews.call([ @puzzle_card_season_id ], locale: locale.to_s).fetch(@puzzle_card_season_id).title

  def wrong_title = (DECOYS - [ answer_title(:en) ]).first

  def open_from_hub(locale)
    sign_in_browser(locale:)
    visit home_path(locale:)
    click_on I18n.t("daily_pixels.show.title", locale:)
  end

  def pick(title)
    find("#daily-pixel-field").fill_in(with: title)
    find("button.daily-pixel__pick", text: title).click
  end

  def play(locale:)
    assert_selector ".daily-pixel__odd", count: 5
    assert_selector ".daily-pixel__count", text: "1/5"
    assert_selector "li.daily-pixel__attempt--open", count: 5

    pick(wrong_title)
    assert_selector "li.daily-pixel__attempt--miss", count: 1
    assert_selector ".daily-pixel__count", text: "2/5"
    assert_selector ".daily-pixel__odd", count: 5

    answer = answer_title(locale)
    pick(answer)
    assert_selector ".daily-pixel__result", text: /\A#{Regexp.escape(I18n.t("daily_pixels.show.result_found", locale:))} · /i
    assert_selector ".daily-pixel__title", text: answer
    assert_selector ".daily-pixel__capsule .daily-pixel__capsule-odds"
    assert_no_selector "#daily-pixel-field"
    find("#daily-pixel-capsule button", text: /#{Regexp.escape(I18n.t("daily_pixels.show.capsule_collect", locale:))}/i).click
    assert_selector "#daily-pixel-capsule a", text: /#{Regexp.escape(I18n.t("daily_pixels.show.capsule_open", locale:))}/i
    assert_no_selector "#daily-pixel-capsule button"
  end

  %i[en fr].each do |locale|
    test "a player opens the puzzle in the wide modal over the hub, misses once then finds the game, in #{locale}" do
      open_from_hub(locale)

      assert_selector "dialog#daily-pixel-modal[open] .daily-pixel__odds"
      assert_selector ".hub"
      play(locale:)

      find("dialog#daily-pixel-modal[open] .daily-pixel__close").click
      assert_no_selector "dialog#daily-pixel-modal[open]"
      assert_current_path home_path(locale:)
      assert_selector ".daily-pixel-panel__state", text: %r{\A2/5}
      assert_selector "a[href='#{daily_pixel_path(locale:)}']:focus"
    end

    test "a player opens the puzzle as a screen of its own on a phone, misses once then finds the game, in #{locale}" do
      resize_to(*PHONE_SIZE)
      open_from_hub(locale)

      assert_current_path daily_pixel_path(locale:)
      assert_no_selector "dialog[open]"
      assert_selector ".top-bar__phone-back"
      assert_no_selector ".daily-pixel__close", visible: :visible
      play(locale:)
    end
  end

  def settled
    page.evaluate_async_script("document.fonts.ready.then(() => arguments[0](true))")
    page.document.synchronize(5) do
      first = yield
      sleep 0.3
      yield == first ? first : raise(Capybara::ExpectationNotMet, "the layout is still moving")
    end
  end

  test "the suggestions float over the attempts without moving the screen" do
    open_from_hub(:en)
    assert_selector ".daily-pixel__odd", count: 5
    top = -> { page.evaluate_script("document.querySelector('.daily-pixel__attempts').getBoundingClientRect().top") }
    height = -> { page.evaluate_script("document.querySelector('dialog .daily-pixel').getBoundingClientRect().height") }
    before = settled { [ top.call, height.call ] }
    middle = page.evaluate_script("(() => { const r = document.querySelector('dialog .daily-pixel').getBoundingClientRect(); return (r.top + r.bottom) / 2 - window.innerHeight / 2 })()")
    assert_in_delta 0, middle, 2

    find("#daily-pixel-field").fill_in(with: "Ze")

    assert_selector "button.daily-pixel__pick", minimum: 1
    assert_in_delta before.first, top.call, 1
    assert_in_delta before.last, height.call, 1
  end
end
