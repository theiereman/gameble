require "test_helper"
require_relative "../../support/hidden_back_office"
require_relative "../../support/steam_sign_in"
require_relative "../../../app/domains/accounts/test/support/announcement_records"
require_relative "../../../app/domains/accounts/test/support/moderation_records"
require_relative "../../../app/domains/accounts/test/support/exceptional_communication_records"

module BackOffice
  class DashboardControllerTest < ActionDispatch::IntegrationTest
    include HiddenBackOffice
    include SteamSignIn
    include AnnouncementRecords
    include ModerationRecords
    include ExceptionalCommunicationRecords

    def sign_in_origin = "/fr"

    [ :moderator, :administrator ].each do |role|
      test "a #{role} opens the back-office, with the moderation tiles and no report waiting" do
        sign_in(accounts_players(role))

        get back_office_path(locale: :fr)

        assert_response :success
        assert_select "h1", "Le back-office de la Confrérie"
        assert_select "#office-group-moderation", "Modération"
        assert_select "a.office-tile[href='/fr/back-office/reports'] .office-tile__title", "Les signalements"
        assert_select "a.office-tile[href='/fr/back-office/bans'] .office-tile__title", "Les bannis"
        assert_select "a.office-tile[href='/fr/back-office/history'] .office-tile__title", "L'historique"
        assert_select "a.office-tile[href='/fr/back-office/reports'] svg.pixel-icon"
        assert_select "a.office-tile[href='/fr/back-office/reports'] .office-tile__status", false
        assert_select ".top-bar__start > a.top-bar__home:first-child[href='/fr']"
        assert_select ".top-bar__start > a.button--secondary[href='/fr']", "Pont"
        assert_select "a[href='/fr/back-office']", false
        assert_select "body.is-back-office"
        assert_select "#atmosphere", false
        assert_select ".tab-bar", false
      end
    end

    test "the communications tile counts the generated drafts awaiting a reading" do
      sign_in(accounts_players(:administrator))
      get back_office_path(locale: :en)
      assert_select "a.office-tile[href='/en/back-office/exceptional-communications'] .office-tile__status", false

      2.times { create_generated_draft }
      create_manual_communication
      get back_office_path(locale: :en)

      assert_select "a.office-tile[href='/en/back-office/exceptional-communications'] .office-tile__status--count", "2 drafts to read"
    end

    test "the back-office counts the reported players awaiting the staff" do
      reporters = (1..2).map { create_player(steam_id: "7656119796037000#{it}") }
      [ accounts_players(:player), accounts_players(:administrator) ].each do |reported|
        reporters.each { |reporter| report(reported, reporter:, reason: "cheating") }
      end
      report(accounts_players(:banned), reporter: reporters.first, reason: "other")
      sign_in(accounts_players(:moderator))

      get back_office_path(locale: :fr)

      assert_select "a.office-tile--urgent[href='/fr/back-office/reports'] .office-tile__status--count", "2 en attente"
    end

    test "the back-office opens with the staff queue's panel, its list loaded in its frame and kept live by the player's stream" do
      report(accounts_players(:player), reason: "cheating")
      sign_in(accounts_players(:moderator))

      get back_office_path(locale: :en)

      assert_response :success
      assert_select ".stack > h1 + section.panel.staff-queue[aria-labelledby=staff-queue-title][data-controller=staff-queue]" do
        assert_select "> h2#staff-queue-title.kicker[tabindex='-1']:first-child", "To review"
        assert_select "turbo-frame#staff-queue-items[src=?][loading=lazy][target=_top]", staff_queue_path(locale: :en)
      end
      assert_operator response.body.index("staff-queue-items"), :<, response.body.index("office-group-moderation")
      assert_select ".player-chip__button #player-menu-badge .player-chip__badge", "1"
      assert_select "turbo-cable-stream-source[channel=PlayerStreamChannel]", 1
      assert_html_fixture "staff_queue", ".staff-queue"
    end

    test "a moderator sees the moderation group and the market's" do
      sign_in(accounts_players(:moderator))

      get back_office_path(locale: :fr)

      assert_equal %w[Modération Duels Pixel\ du\ jour Missions Marché], css_select(".office-group__heading").map(&:text)
      assert_select "a.office-tile", 8
      assert_select "a[href='/fr/back-office/themes']", false
    end

    test "an administrator sees every tool, grouped, the job queue outside Turbo" do
      sign_in(accounts_players(:administrator))

      get back_office_path(locale: :fr)

      assert_equal %w[Modération Catalogue Communication Duels Pixel\ du\ jour Missions Marché Technique], css_select(".office-group__heading").map(&:text)
      assert_select "a.office-tile", 19
      assert_select "a.office-tile[data-office-tile='jobs'][data-turbo='false'][href='/back-office/jobs/']"
    end

    test "the back-office shows a live announcement on its tile" do
      show_announcement!(message_en: "Hello", message_fr: "Bonjour")
      sign_in(accounts_players(:administrator))

      get back_office_path(locale: :fr)

      assert_select "a[data-office-tile='announcements'] .office-tile__status--live", "En ligne"
    end
  end
end
