require "test_helper"
require_relative "../../support/game_packs"
require_relative "../../support/steam_sign_in"
require_relative "../../../app/domains/game/test/support/daily_bonuses"
require_relative "../../../app/domains/game/test/support/mission_records"

module BackOffice
  class MissionsControllerTest < ActionDispatch::IntegrationTest
    include DailyBonuses
    include GamePacks
    include MissionRecords
    include SteamSignIn

    TODAY = Date.new(2027, 1, 13)

    setup do
      travel_to(TODAY.in_time_zone("UTC") + 15.hours)
      sign_in(accounts_players(:moderator))
    end

    def cell(period, mission, figure) = "[data-mission-period='#{period}'] [data-mission=#{mission}] [data-mission-figure=#{figure}]"

    test "staff read each day's and each week's missions, the latest first, with their finishers and their share, in both languages" do
      players = accounts_players(:player, :administrator)
      players.each { record_daily_bonus_claim(it, day: TODAY - 1, pack: create_pack(it, kind: :bonus)) }
      mission_completion!(players.first, "weekly_capsules", day: TODAY - 2)

      { fr: [ "Les missions", "Missions du jour", "Missions de la semaine", "13 janvier 2027", "Ouvrir 350 capsules", /\A50[[:space:]]?%\z/ ],
        en: [ "The missions", "Today's missions", "This week's missions", "January 13, 2027", "Open 350 capsules", "50%" ] }.each do |locale, (heading, days, weeks, date, name, share)|
        get back_office_missions_path(locale:)

        assert_response :success
        assert_select "h1", heading
        assert_select "h2#missions-days", days
        assert_select "h2#missions-weeks", weeks
        assert_equal [ "2027-01-13", "2027-01-12" ], css_select("[data-mission-figures=days] [data-mission-period]").first(2).map { it["data-mission-period"] }
        assert_equal %w[2027-01-11 2027-01-04 2026-12-28 2026-12-21], css_select("[data-mission-figures=weeks] [data-mission-period]").map { it["data-mission-period"] }
        assert_select "[data-mission-figures=days] tbody:first-of-type th", date
        assert_select "[data-mission-period='2027-01-11'] [data-mission=weekly_capsules] td", name
        assert_select cell("2027-01-11", "weekly_capsules", "active"), "2"
        assert_select cell("2027-01-11", "weekly_capsules", "finished"), "1"
        assert_select cell("2027-01-11", "weekly_capsules", "share"), share
      end
    end

    test "a period with no active player shows zero and a dash for the share" do
      get back_office_missions_path(locale: :en)

      assert_select cell("2027-01-11", "weekly_capsules", "active"), "0"
      assert_select cell("2027-01-11", "weekly_capsules", "finished"), "0"
      assert_select cell("2027-01-11", "weekly_capsules", "share"), "—"
    end
  end
end
