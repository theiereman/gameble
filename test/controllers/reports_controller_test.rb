require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/accounts/test/support/moderation_records"
require_relative "../../app/domains/game/test/support/squad_fixtures"

class ReportsControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include SteamSignIn
  include Friendships
  include ModerationRecords
  include SquadFixtures

  setup do
    @owner = accounts_players(:player)
    @reporter = create_player(steam_id: "76561197960390201")
  end

  def report_path_of(owner, locale: :en) = brother_report_path(locale:, token: owner.token)

  test "a signed-in visitor of a profile sees SIGNALER and the dialog with four reasons" do
    sign_in(@reporter)

    get brother_path(locale: :fr, token: @owner.token)

    assert_response :success
    assert_select ".profile-band button[aria-haspopup=dialog][data-dialog-opener-dialog-value=report-dialog]", "SIGNALER"
    assert_select ".profile-band__meta button", 1
    assert_select ".profile-band button", 2
    assert_select "dialog#report-dialog form[action=?][method=post]", report_path_of(@owner, locale: :fr)
    assert_equal [ "Pseudo inapproprié", "Triche ou abus", "Harcèlement", "Autre" ],
      css_select("#report-dialog .report-dialog__reason span").map(&:text)
    assert_select "#report-dialog input[type=radio][name=reason][required]", 4
    assert_select "#report-dialog button[type=submit]", "ENVOYER LE SIGNALEMENT"
    assert_select "#report-dialog", text: /Le joueur ne verra pas qui l'a signalé/
  end

  test "a signed-out visitor's SIGNALER and ÉCHANGE show greyed and disabled, and no report dialog is sent" do
    get brother_path(locale: :fr, token: @owner.token)

    assert_response :success
    assert_select ".profile-band button[disabled]:not([aria-haspopup])", 2
    assert_select ".profile-band__meta button[disabled]", "SIGNALER"
    assert_select ".profile-band__identity > button[disabled][aria-label^='Échange avec ']", "ÉCHANGE"
    assert_select "#report-dialog", false
  end

  test "a player reports a profile with one reason and is thanked; the reported player learns nothing" do
    sign_in(@reporter)

    assert_difference -> { report_count }, 1 do
      post report_path_of(@owner), params: { reason: "harassment" }
    end

    assert_redirected_to brother_path(locale: :en, token: @owner.token)
    report = sole_report
    assert_equal [ @reporter, @owner, "harassment" ], [ report.reporter, report.reported, report.reason ]
    follow_redirect!
    assert_select ".toast", text: /The moderation team will review this profile\. The player will not see who reported them\./

    # The reported player's own pages carry no trace of the report.
    delete session_path
    sign_in(@owner)
    get brother_path(locale: :en, token: @owner.token)
    assert_no_match(/moderator|#{@reporter.token}|#{@reporter.steam_id}/, response.body)
    assert_no_match(/will review this profile\. The player will not/, response.body.sub(%r{<dialog id="report-dialog".*?</dialog>}m, ""))
  end

  test "a repeat is thanked the same and adds nothing" do
    sign_in(@reporter)
    post report_path_of(@owner), params: { reason: "cheating" }

    assert_no_difference -> { report_count } do
      post report_path_of(@owner), params: { reason: "other" }
    end
    assert_redirected_to brother_path(locale: :en, token: @owner.token)
    assert_nil flash[:alert]
    assert_predicate flash[:notice], :present?
  end

  test "no or an unknown reason is refused with a message and stores nothing" do
    sign_in(@reporter)

    [ {}, { reason: "spam" } ].each do |params|
      assert_no_difference -> { report_count } do
        post report_path_of(@owner), params:
      end
      assert_redirected_to brother_path(locale: :en, token: @owner.token)
      assert_equal "Choose a reason to send the report.", flash[:alert]
    end
  end

  test "a visitor is refused and sent to the landing; nothing is stored" do
    assert_no_difference -> { report_count } do
      post report_path_of(@owner), params: { reason: "cheating" }
    end

    assert_redirected_to home_path(locale: :en)
    assert_nil flash[:alert]
  end

  test "reporting oneself is refused" do
    sign_in(@owner)

    assert_no_difference -> { report_count } do
      post report_path_of(@owner), params: { reason: "cheating" }
    end
    assert_equal "You cannot report your own profile.", flash[:alert]
  end

  test "a hidden profile or an unknown token is the unavailable page, and cannot be reported" do
    sign_in(@reporter)
    @owner.update!(visibility: "private")

    assert_no_difference -> { report_count } do
      post report_path_of(@owner), params: { reason: "cheating" }
      assert_response :not_found
      post brother_report_path(locale: :en, token: "1" * 24), params: { reason: "cheating" }
      assert_response :not_found
    end
  end

  test "a friend whose profile is private can still be reported from Amis" do
    @owner.update!(visibility: "private")
    make_friends(@owner, @reporter)
    sign_in(@reporter)

    assert_difference -> { report_count }, 1 do
      post report_path_of(@owner), params: { reason: "inappropriate_name", from: "friends" }
    end

    assert_redirected_to friends_path(locale: :en)
  end

  test "staff report a private, a friends-only and a banned profile they may read" do
    banned = accounts_players(:banned)
    sign_in(accounts_players(:moderator))

    assert_difference -> { report_count }, 2 do
      @owner.update!(visibility: "private")
      post report_path_of(@owner), params: { reason: "cheating" }
      assert_redirected_to brother_path(locale: :en, token: @owner.token)
      assert_predicate flash[:notice], :present?

      post report_path_of(banned), params: { reason: "other" }
      assert_redirected_to brother_path(locale: :en, token: banned.token)
      assert_predicate flash[:notice], :present?
    end
  end

  test "a report sent from a friend's profile comes back to the Friends screen" do
    make_friends(@owner, @reporter)
    @owner.update!(visibility: "friends_only")
    sign_in(@reporter)

    assert_difference -> { report_count }, 1 do
      post report_path_of(@owner), params: { reason: "harassment", from: "friends" }
    end
    assert_redirected_to friends_path(locale: :en)
    assert_predicate flash[:notice], :present?

    post report_path_of(@owner), params: { from: "friends" }
    assert_redirected_to friends_path(locale: :en)
    assert_equal "Choose a reason to send the report.", flash[:alert]
  end

  test "a report sent from a squad member's profile comes back to the reporter's squad page, or to the directory once out of it" do
    world = build_squad_world
    reporter, reported = world.public_members.first(2)
    sign_in(reporter)

    assert_difference -> { report_count }, 1 do
      post report_path_of(reported), params: { reason: "harassment", from: "squad" }
    end
    assert_redirected_to squad_path(locale: :en, token: world.public_squad.token)

    sign_in(@reporter)
    post report_path_of(@owner), params: { reason: "cheating", from: "squad" }
    assert_redirected_to squads_path(locale: :en)
  end

  test "a player is limited per minute" do
    sign_in(@reporter)

    with_counting_rate_limit(ReportsController) do
      10.times { post report_path_of(@owner), params: { reason: "cheating" } }
      assert_redirected_to brother_path(locale: :en, token: @owner.token)

      post report_path_of(@owner), params: { reason: "cheating" }
      assert_redirected_to home_path(locale: :en)
      assert_equal "Too many attempts in a minute. Try again in a moment.", flash[:alert]
    end
  end

  test "a player reports a squad name from its page: the server names the leader and the text, and the squad page shows the report button to non-leaders only" do
    world = build_squad_world
    squad = world.public_squad
    sign_in(@reporter.tap { it.update!(visibility: :public) })

    get squad_path(locale: :en, token: squad.token)
    assert_select "dialog#squad-report-dialog form[action=?]", squad_report_path(locale: :en, token: squad.token)

    assert_difference -> { report_count }, 1 do
      post squad_report_path(locale: :en, token: squad.token), params: { reason: "other", subject_text: "forged", player: @owner.token }
    end
    assert_redirected_to squad_path(locale: :en, token: squad.token)
    report = sole_report
    assert_equal [ world.public_members.first, "squad_name", squad.token, "Les Veilleurs", "inappropriate_name" ],
      [ report.reported, report.subject_kind, report.subject_token, report.subject_text, report.reason ]

    delete session_path
    sign_in(world.public_members.first)
    get squad_path(locale: :en, token: squad.token)
    assert_select "dialog#squad-report-dialog", false
    assert_no_difference -> { report_count } do
      post squad_report_path(locale: :en, token: squad.token)
    end
    assert_equal "You cannot report your own profile.", flash[:alert]
  end

  test "a squad the reporter cannot see is not found and stores nothing" do
    world = build_squad_world
    sign_in(@reporter)

    assert_no_difference -> { report_count } do
      post squad_report_path(locale: :en, token: world.private_squad.token)
      assert_response :not_found
      post squad_report_path(locale: :en, token: "x" * 24)
      assert_response :not_found
    end
  end
end
