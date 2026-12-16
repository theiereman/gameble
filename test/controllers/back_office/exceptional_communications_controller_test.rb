require "test_helper"
require_relative "../../support/hidden_back_office"
require_relative "../../support/steam_sign_in"
require_relative "../../../app/domains/accounts/test/support/exceptional_communication_records"

module BackOffice
  # The exceptional communications of the back-office, administrators only.
  class ExceptionalCommunicationsControllerTest < ActionDispatch::IntegrationTest
    include HiddenBackOffice
    include SteamSignIn
    include ExceptionalCommunicationRecords

    setup do
      @administrator = accounts_players(:administrator)
    end

    def create_communication(published: true, text_en: "Maintenance tonight")
      Accounts::CreateExceptionalCommunication.new.call(staff: @administrator, text_fr: "Maintenance ce soir", text_en:, published:).value!
    end

    test "generated drafts show apart with their mark until published" do
      draft = create_generated_draft
      manual = create_communication(published: false)
      sign_in(@administrator)

      get back_office_exceptional_communications_path(locale: :en)

      assert_select "[data-communications-awaiting] [data-communication-token='#{draft.token}'] [data-communication-generated]", "Generated draft"
      assert_select "[data-communications-awaiting] [data-communication-token='#{manual.token}']", false
      assert_select "[data-communication-token='#{manual.token}'] [data-communication-generated]", false

      post publish_back_office_exceptional_communication_path(locale: :en, token: draft.token)
      get back_office_exceptional_communications_path(locale: :en)

      assert_select "[data-communications-awaiting]", false
      assert_select "[data-communication-token='#{draft.token}'][data-communication-state=published]"
    end

    def recent_season_event
      Accounts::AnnouncementEvents.event("season_published", catalog_seasons(:one).number)
    end

    test "a recent published season with no draft offers its fallback text, and using it saves an unpublished draft" do
      event = recent_season_event
      sign_in(@administrator)

      get back_office_exceptional_communications_path(locale: :en)

      assert_select "[data-communication-fallback='#{event}'] button", "Use the fallback text"
      assert_select "[data-communication-fallback='#{event}'] p[lang=en]", Accounts::AnnouncementEvents.fallback(event)[:english]

      post fallback_back_office_exceptional_communications_path(locale: :en), params: { event: }

      assert_redirected_to back_office_exceptional_communications_path(locale: :en)
      draft = sole_exceptional_communication
      assert_equal [ event, false, false ], [ draft.event, draft.published?, draft.generated? ]
      get back_office_exceptional_communications_path(locale: :en)
      assert_select "[data-communications-fallbacks]", false
      assert_select "[data-communication-token='#{draft.token}'][data-communication-state=draft]"
    end

    test "a generated draft for the season removes the offer" do
      event = recent_season_event
      create_generated_draft(event:)
      sign_in(@administrator)

      get back_office_exceptional_communications_path(locale: :en)

      assert_select "[data-communications-fallbacks]", false
    end

    test "a season published long ago offers nothing" do
      catalog_seasons(:one).update_columns(published_at: 30.days.ago)
      sign_in(@administrator)

      get back_office_exceptional_communications_path(locale: :en)

      assert_select "[data-communications-fallbacks]", false
    end

    test "an unknown event is refused" do
      sign_in(@administrator)

      post fallback_back_office_exceptional_communications_path(locale: :en), params: { event: "market_opened:1" }

      assert_redirected_to back_office_exceptional_communications_path(locale: :en)
      assert_equal 0, exceptional_communication_count
    end

    test "a moderator cannot use a fallback text" do
      sign_in(accounts_players(:moderator))

      post fallback_back_office_exceptional_communications_path(locale: :en), params: { event: "season_published:1" }

      assert_response :forbidden
      assert_equal 0, exceptional_communication_count
    end

    test "an administrator sees every communication, newest first, and the form for a new one" do
      older = create_communication(text_en: "Older")
      newer = create_communication(published: false, text_en: "Newer")
      sign_in(@administrator)

      get back_office_exceptional_communications_path(locale: :en)

      assert_response :success
      assert_select "h1", "The exceptional communications"
      assert_select "form[action='/en/back-office/exceptional-communications'][method=post] textarea[name=text_fr][required]"
      assert_equal [ newer.token, older.token ], css_select("[data-communication-token]").map { it["data-communication-token"] }
      assert_select "[data-communication-token='#{older.token}'][data-communication-state=published]" do
        assert_select "form[action='/en/back-office/exceptional-communications/#{older.token}/withdraw'] button", "Withdraw"
        assert_select "textarea[name=text_en]", "Older"
      end
      assert_select "[data-communication-token='#{newer.token}'][data-communication-state=draft]" do
        assert_select "form[action='/en/back-office/exceptional-communications/#{newer.token}/publish'] button", "Publish"
      end
      assert_select "[style]", false
    end

    test "the dashboard leads an administrator to the communications" do
      sign_in(@administrator)

      get back_office_path(locale: :fr)

      assert_select "a[href='/fr/back-office/exceptional-communications'] .office-tile__title", "Les communications exceptionnelles"
    end

    test "an administrator creates a communication with its schedule" do
      sign_in(@administrator)

      post back_office_exceptional_communications_path(locale: :fr), params: {
        text_fr: "Tournoi ce week-end", text_en: "Tournament this weekend", published: "1", starts_on: "2026-12-20",
        repeat_every_days: "7", repeat_for_days: "2", repeat_until: "2027-01-03"
      }

      assert_redirected_to back_office_exceptional_communications_path(locale: :fr)
      assert_equal "La communication est enregistrée.", flash[:notice]
      communication = sole_exceptional_communication
      assert_predicate communication, :published?
      assert_equal [ 7, 2, Date.new(2027, 1, 3) ], [ communication.repeat_every_days, communication.repeat_for_days, communication.repeat_until ]
    end

    test "a missing text or a bad schedule is refused with the reason" do
      sign_in(@administrator)

      assert_no_difference -> { exceptional_communication_count } do
        post back_office_exceptional_communications_path(locale: :en), params: { text_fr: "Bonjour", text_en: "" }
        assert_equal "Write the communication in both languages, 280 characters at most each.", flash[:alert]

        post back_office_exceptional_communications_path(locale: :en), params: { text_fr: "a", text_en: "b", starts_on: "2026-12-20", ends_on: "2026-12-01" }
        assert_match(/dates and repeat/, flash[:alert])
      end
    end

    test "an administrator edits, withdraws and publishes again a communication" do
      communication = create_communication
      sign_in(@administrator)

      patch back_office_exceptional_communication_path(locale: :en, token: communication.token), params: { text_fr: "Corrigé", text_en: "Fixed" }
      assert_equal "Fixed", communication.reload.text_en

      patch back_office_exceptional_communication_path(locale: :en, token: communication.token), params: {
        text_fr: "Corrigé", text_en: "Fixed", starts_on: "2026-12-20", repeat_every_days: "7", repeat_for_days: "2", repeat_until: "2027-01-03"
      }
      communication.reload
      assert_equal [ Date.new(2026, 12, 20), 7, 2, Date.new(2027, 1, 3) ],
        [ communication.starts_on, communication.repeat_every_days, communication.repeat_for_days, communication.repeat_until ]

      post withdraw_back_office_exceptional_communication_path(locale: :en, token: communication.token)
      assert_not communication.reload.published?
      assert_equal "The communication is withdrawn.", flash[:notice]

      post publish_back_office_exceptional_communication_path(locale: :en, token: communication.token)
      assert_predicate communication.reload, :published?
    end

    test "a repeat interval beyond ten years is refused" do
      sign_in(@administrator)

      assert_no_difference -> { exceptional_communication_count } do
        post back_office_exceptional_communications_path(locale: :en), params: {
          text_fr: "a", text_en: "b", starts_on: "2026-12-20", repeat_every_days: "99999999999", repeat_for_days: "1"
        }
      end
      assert_match(/dates and repeat/, flash[:alert])
    end

    test "an administrator dismisses a generated draft, which leaves the list and the dashboard count" do
      draft = create_generated_draft
      sign_in(@administrator)

      get back_office_exceptional_communications_path(locale: :en)
      assert_select "[data-communications-awaiting] [data-communication-token='#{draft.token}'] form[action='/en/back-office/exceptional-communications/#{draft.token}/dismiss'] button", "Dismiss"
      get back_office_path(locale: :en)
      assert_equal 1, Accounts::ExceptionalCommunications.awaiting_validation_count

      post dismiss_back_office_exceptional_communication_path(locale: :en, token: draft.token)

      assert_redirected_to back_office_exceptional_communications_path(locale: :en)
      assert_equal "The draft is dismissed.", flash[:notice]
      assert_equal 0, Accounts::ExceptionalCommunications.awaiting_validation_count
      get back_office_exceptional_communications_path(locale: :en)
      assert_select "[data-communications-awaiting]", false

      post dismiss_back_office_exceptional_communication_path(locale: :en, token: draft.token)
      assert_equal "That communication is already dismissed.", flash[:alert]
    end

    test "a moderator is refused the communications" do
      communication = create_communication
      sign_in(accounts_players(:moderator))

      get back_office_exceptional_communications_path(locale: :en)
      assert_response :forbidden
      post withdraw_back_office_exceptional_communication_path(locale: :en, token: communication.token)
      post dismiss_back_office_exceptional_communication_path(locale: :en, token: communication.token)

      assert_predicate communication.reload, :published?
      assert_nil communication.dismissed_at
    end
  end
end
