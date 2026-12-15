require "test_helper"
require_relative "../../support/hidden_back_office"
require_relative "../../support/steam_sign_in"
require_relative "../../../app/domains/game/test/support/daily_pixel_records"

module BackOffice
  # The Daily Pixel's recent days, staff only: counts of players, finders and failures.
  class DailyPixelsControllerTest < ActionDispatch::IntegrationTest
    include HiddenBackOffice
    include SteamSignIn
    include DailyPixelRecords

    test "staff read each day's figures, the latest first" do
      today = Game::DailyPixel::Draw.new.call(date: Date.new(2026, 12, 15)).value!
      yesterday = Game::DailyPixel::Draw.new.call(date: Date.new(2026, 12, 14)).value!
      daily_pixel_play!(today, accounts_players(:player), attempts: 2, found: true)
      daily_pixel_play!(today, accounts_players(:moderator), attempts: 5, found: false)
      daily_pixel_play!(today, accounts_players(:administrator), attempts: 1, found: false, finished: false)
      daily_pixel_play!(yesterday, accounts_players(:player), attempts: 4, found: true)

      %i[moderator administrator].each do |role|
        sign_in(accounts_players(role))
        get back_office_daily_pixel_path(locale: :en)

        assert_response :success
        assert_select "h1", "The Daily Pixel"
        assert_equal %w[2026-12-15 2026-12-14], css_select("[data-daily-pixel-day]").map { it["data-daily-pixel-day"] }
        assert_select "[data-daily-pixel-day='2026-12-15'] [data-daily-pixel-figure=players]", "3"
        assert_select "[data-daily-pixel-day='2026-12-15'] [data-daily-pixel-figure=finders]", "1"
        assert_select "[data-daily-pixel-day='2026-12-15'] [data-daily-pixel-figure=failures]", "1"
        assert_select "[data-daily-pixel-day='2026-12-15'] [data-daily-pixel-figure=playing]", "1"
        assert_select "[data-daily-pixel-day='2026-12-14'] [data-daily-pixel-figure=found_at_4]", "1"
        delete session_path(locale: :en)
      end
    end

    test "without any puzzle it says so" do
      sign_in(accounts_players(:moderator))

      get back_office_daily_pixel_path(locale: :en)

      assert_response :success
      assert_select "[data-daily-pixel-empty]", text: /Nobody has played/
    end

    test "the page speaks French" do
      sign_in(accounts_players(:moderator))

      get back_office_daily_pixel_path(locale: :fr)

      assert_select "h1", "Le Pixel du jour"
    end

    test "the back-office home links to it for staff" do
      sign_in(accounts_players(:moderator))

      get back_office_path(locale: :en)

      assert_select "a[data-office-tile=daily-pixel]"
    end

    test "a player does not find it" do
      sign_in(accounts_players(:player))

      get back_office_daily_pixel_path(locale: :en)

      assert_unknown_address
    end

    test "a visitor does not find it" do
      get back_office_daily_pixel_path(locale: :en)

      assert_unknown_address
    end
  end
end
