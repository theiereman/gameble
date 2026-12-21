require "test_helper"
require_relative "../../support/counting_rate_limit"
require_relative "../../support/hidden_back_office"
require_relative "../../support/steam_sign_in"
require_relative "../../../app/domains/accounts/test/support/moderation_records"

module BackOffice
  class ReportsControllerTest < ActionDispatch::IntegrationTest
    include CountingRateLimit
    include HiddenBackOffice
    include SteamSignIn
    include ModerationRecords

    def sign_in_origin = "/fr"

    setup do
      @target = accounts_players(:player)
      @target.update!(persona_name: "Gabe")
      @administrator = accounts_players(:administrator)
      @reporters = (1..3).map { create_player(steam_id: "7656119796035000#{it}") }
      report(@target, @reporters[0], "cheating", 2.hours.ago)
      report(@target, @reporters[1], "cheating", 3.hours.ago)
      report(@target, @reporters[2], "harassment", 4.hours.ago)
      report(@administrator, @reporters[0], "other", 1.hour.ago)
    end

    def report(reported, reporter, reason, at)
      report_at!(reported, reporter:, reason:, created_at: at)
    end

    def row(player) = "tr[data-player-token='#{player.token}']"

    test "a moderator reads the queue: the latest report first, the counts per reason, BANNIR or the refusal, CLASSER" do
      moderator = accounts_players(:moderator)
      sign_in(moderator)

      get back_office_reports_path(locale: :fr)

      assert_response :success
      assert_select "h1", "Les signalements"
      assert_select "tbody tr", 2
      assert_select "tbody tr:first-child[data-player-token='#{@administrator.token}']"
      assert_select "#{row(@target)} a[href='/fr/brothers/#{@target.token}']", "Gabe"
      assert_select "#{row(@target)} td[data-report-reason=cheating]", "2"
      assert_select "#{row(@target)} td[data-report-reason=harassment]", "1"
      assert_select "#{row(@target)} td[data-report-reason=other]", "0"
      assert_select "#{row(@target)} td[data-report-total='3']", "3"
      assert_select "#{row(@target)} form[action='/fr/back-office/bans'][method=post][data-turbo-confirm]" do
        assert_select "input[type=hidden][name=token][value='#{@target.token}']"
        assert_select "button.button--danger", "BANNIR"
      end
      assert_select "#{row(@target)} form[action='/fr/back-office/reports/#{@target.token}/dismiss'][data-turbo-confirm] button", "CLASSER"
      assert_select "#{row(@administrator)} form", false
      assert_select "#{row(@administrator)} [data-ban-refusal=outranked]", I18n.t("errors.accounts.outranked", locale: :fr)
      assert_select "#{row(@administrator)} [data-dismiss-refusal=outranked]", I18n.t("errors.accounts.outranked", locale: :fr)
      [ @target, @administrator, moderator ].each { |player| assert_not_includes response.body, player.id.to_s }
    end

    test "a squad name report shows as its own row with the text as reported, no ban, and CLASSER closes that subject only" do
      squad_name_report!(reporter: @reporters[0], reported: @target, token: "q" * 24, text: "Nom abusif", created_at: 1.minute.ago)
      sign_in(accounts_players(:moderator))

      get back_office_reports_path(locale: :fr)

      assert_select "tbody tr[data-player-token='#{@target.token}']", 2
      assert_select "tr[data-subject-kind=squad_name] td[data-report-subject]", "Nom d'escouade\u202f: Nom abusif"
      assert_select "tr[data-subject-kind=squad_name] form[action*='/bans']", false
      assert_select "tr[data-subject-kind=squad_name] form[action*='subject_kind=squad_name']"

      post back_office_dismiss_reports_path(locale: :fr, token: @target.token, subject_kind: "squad_name", subject_token: "q" * 24)

      assert_redirected_to back_office_reports_path(locale: :fr)
      assert awaiting_profile_report_against?(@target)
      assert_equal 0, unhandled_squad_name_report_count
    end

    test "a moderator sees the refusal on a reported moderator's row; an administrator sees both buttons and bans" do
      moderator = accounts_players(:moderator)
      other_moderator = create_player(steam_id: "76561197960350009", role: :moderator)
      report(other_moderator, @reporters[1], "cheating", 30.minutes.ago)
      sign_in(moderator)

      get back_office_reports_path(locale: :fr)

      [ other_moderator, @administrator ].each do |outranking|
        assert_select "#{row(outranking)} form", false
        assert_select "#{row(outranking)} [data-ban-refusal=outranked]"
        assert_select "#{row(outranking)} [data-dismiss-refusal=outranked]"
      end

      post back_office_bans_path(locale: :fr), params: { token: other_moderator.token, reason: "Rude name" }
      assert_equal I18n.t("errors.accounts.outranked", locale: :fr), flash[:alert]
      post back_office_dismiss_reports_path(locale: :fr, token: other_moderator.token)
      assert_equal I18n.t("errors.accounts.outranked", locale: :fr), flash[:alert]
      assert_not other_moderator.reload.banned?
      assert awaiting_report_against?(other_moderator)

      sign_in(@administrator)
      get back_office_reports_path(locale: :fr)

      assert_select "#{row(other_moderator)} button", "BANNIR"
      assert_select "#{row(other_moderator)} button", "CLASSER"
      post back_office_bans_path(locale: :fr), params: { token: other_moderator.token, reason: "Rude name" }
      assert_redirected_to back_office_reports_path(locale: :fr)
      assert_predicate other_moderator.reload, :banned?
    end

    test "an administrator reads the queue in English, their own row without actions" do
      sign_in(@administrator)

      get back_office_reports_path(locale: :en)

      assert_select "h1", "The reports"
      assert_select "#{row(@administrator)} form, #{row(@administrator)} [data-ban-refusal], #{row(@administrator)} [data-dismiss-refusal]", false
      assert_select "#{row(@target)} button", "BAN"
      assert_select "#{row(@target)} button", "DISMISS"
    end

    test "an empty queue says so" do
      handle_all_reports!
      sign_in(accounts_players(:moderator))

      get back_office_reports_path(locale: :fr)

      assert_select "tbody", false
      assert_select "main .panel", I18n.t("back_office.reports.index.empty", locale: :fr)
    end

    test "a moderator classes a player's reports: the row leaves the queue" do
      sign_in(accounts_players(:moderator))

      post back_office_dismiss_reports_path(locale: :fr, token: @target.token)

      assert_redirected_to back_office_reports_path(locale: :fr)
      assert_equal I18n.t("back_office.reports.dismiss.dismissed", name: "Gabe", locale: :fr), flash[:notice]
      follow_redirect!
      assert_select row(@target), false
      assert_select row(@administrator)
    end

    test "a malformed subject is refused instead of failing, and a squad name report against a higher rank is classed" do
      moderator = accounts_players(:moderator)
      sign_in(moderator)

      post back_office_dismiss_reports_path(locale: :fr, token: @target.token), params: { subject_kind: [ "squad_name" ], subject_token: { a: "b" } }
      assert_redirected_to back_office_reports_path(locale: :fr)
      assert_equal I18n.t("errors.accounts.invalid_subject", locale: :fr), flash[:alert]
      follow_redirect!

      squad_name_report!(reporter: @reporters[1], reported: @administrator, token: "r" * 24, text: "Nom", created_at: 1.minute.ago)
      post back_office_dismiss_reports_path(locale: :fr, token: @administrator.token, subject_kind: "squad_name", subject_token: "r" * 24)
      assert_nil flash[:alert]
      assert_equal 0, unhandled_squad_name_report_count
    end

    test "classing reports already classed, or an unknown player's, is refused" do
      sign_in(accounts_players(:moderator))
      post back_office_dismiss_reports_path(locale: :fr, token: @target.token)

      post back_office_dismiss_reports_path(locale: :fr, token: @target.token)
      assert_redirected_to back_office_reports_path(locale: :fr)
      assert_equal I18n.t("errors.accounts.no_open_reports", locale: :fr), flash[:alert]

      post back_office_dismiss_reports_path(locale: :fr, token: "A" * 24)
      assert_equal I18n.t("errors.accounts.player_not_found", locale: :fr), flash[:alert]
    end

    test "the second page of the queue holds the 51st player, the oldest report" do
      reporter = @reporters.first
      49.times do |index|
        player = create_player(steam_id: "765611979603510#{index.to_s.rjust(2, "0")}")
        report(player, reporter, "other", (index + 1).minutes.ago)
      end
      sign_in(accounts_players(:moderator))

      get back_office_reports_path(locale: :fr)
      assert_select "tbody tr", 50
      assert_select row(@target), false
      assert_select "a[href='/fr/back-office/reports?page=2']"

      get back_office_reports_path(locale: :fr, page: 2)

      assert_response :success
      assert_select "tbody tr", 1
      assert_select row(@target)
      assert_select "a[href='/fr/back-office/reports?page=1']"
    end

    test "more than 30 dismissals a minute are throttled" do
      sign_in(accounts_players(:moderator))

      with_counting_rate_limit(ReportsController) do
        30.times do
          post back_office_dismiss_reports_path(locale: :fr, token: @target.token)
          assert_redirected_to back_office_reports_path(locale: :fr)
        end

        post back_office_dismiss_reports_path(locale: :fr, token: @target.token)
      end

      assert_response :too_many_requests
    end
  end
end
