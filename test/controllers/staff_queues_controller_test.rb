require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/squad_fixtures"

class StaffQueuesControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include SquadFixtures

  FRAME = { "Turbo-Frame" => "staff-queue-items" }.freeze
  STREAM = { "Accept" => "text/vnd.turbo-stream.html" }.freeze

  setup do
    @world = build_squad_world
    @squad = @world.public_squad
    @squad.update_columns(name_review: "flagged", name_review_at: 2.hours.ago)
    @moderator = accounts_players(:moderator)
    @player = accounts_players(:player)
    travel_to(1.hour.ago) { Accounts::ReportPlayer.new.call(reporter: accounts_players(:administrator), reported: @player, reason: "cheating").value! }
  end

  def settle_everything
    Game::Squads::DismissNameFlag.new.call(staff: @moderator, squad_token: @squad.token, name_key: @squad.name_key).value!
    Accounts::DismissReports.new.call(staff: @moderator, player: @player).value!
  end

  test "a staff page carries the slot before the bell with the count, hidden from players" do
    sign_in(@moderator)
    get friends_path(locale: :en)

    assert_response :success
    assert_select ".staff-queue button[popovertarget=staff-queue-panel]" do
      assert_select "#staff-queue-label", "To review, 2 items"
      assert_select "#staff-queue-count[aria-hidden=true]:not([hidden])", "2"
    end
    assert_operator response.body.index("staff-queue-panel"), :<, response.body.index("bell-panel")
    assert_select "#staff-queue-items[src=?][loading=lazy]", staff_queue_path(locale: :en)
    assert_html_fixture "staff_queue", ".staff-queue"
  end

  test "a player's page has no slot" do
    sign_in(@player)
    get friends_path(locale: :en)

    assert_response :success
    assert_select ".staff-queue", false
  end

  test "the slot is not in the back-office and hides its count at zero" do
    settle_everything
    sign_in(@moderator)

    get friends_path(locale: :en)
    assert_select "#staff-queue-count[hidden]"
    assert_select "#staff-queue-label", "To review, nothing waiting"

    get back_office_path(locale: :en)
    assert_select ".staff-queue", false
  end

  test "the frame lists the items oldest first, a name with its two actions posting the key and any other with a link to its page" do
    sign_in(@moderator)

    get staff_queue_path(locale: :en), headers: FRAME

    assert_response :success
    rows = css_select("li.staff-queue__row")
    assert_equal 2, rows.size
    assert_equal "Squad name flagged by Claude", rows.first.at_css(".staff-queue__kind").text
    assert_equal @squad.name, rows.first.at_css(".staff-queue__text").text
    forms = rows.first.css("form")
    assert_equal [ staff_queue_name_keep_path(locale: :en, token: @squad.token), staff_queue_name_decline_path(locale: :en, token: @squad.token) ], forms.map { it["action"] }
    assert_equal [ @squad.name_key ] * 2, forms.map { it.at_css("input[name=name_key]")["value"] }
    assert_equal [ "KEEP THE NAME", "REFUSE THE NAME" ], forms.map { it.at_css("button").text.strip }
    assert_equal "Profile reported", rows.last.at_css(".staff-queue__kind").text
    assert_equal back_office_reports_path(locale: :en), rows.last.at_css("a.staff-queue__open")["href"]
    assert_html_fixture "staff_queue_items", "turbo-frame#staff-queue-items"
  end

  test "an empty queue says there is nothing to review" do
    settle_everything
    sign_in(@moderator)

    get staff_queue_path(locale: :fr), headers: FRAME

    assert_select ".staff-queue__empty", "Rien à traiter."
  end

  test "a non-staff player is refused the list and the decisions" do
    sign_in(@player)
    get staff_queue_path(locale: :en), headers: FRAME
    assert_response :forbidden

    post staff_queue_name_keep_path(locale: :en, token: @squad.token), params: { name_key: @squad.name_key }, headers: STREAM
    assert_response :forbidden
    assert_equal "flagged", @squad.reload.name_review
  end

  test "keeping the name clears it and the answer is the list and the count without the row" do
    sign_in(@moderator)

    assert_difference -> { Rails.configuration.event_store.read.of_type([ Game::SquadNameDismissed ]).count }, 1 do
      post staff_queue_name_keep_path(locale: :en, token: @squad.token), params: { name_key: @squad.name_key }, headers: STREAM
    end

    assert_response :success
    assert_equal "clear", @squad.reload.name_review
    assert_select "turbo-stream[action=replace][target=staff-queue-items]" do
      assert_select "li.staff-queue__row", 1
    end
    assert_select "turbo-stream[target=staff-queue-label]", text: /To review, 1 item/
    assert_select "turbo-stream[target=staff-queue-count]"
  end

  test "refusing the name hides it from everyone but its leader" do
    sign_in(@moderator)

    post staff_queue_name_decline_path(locale: :en, token: @squad.token), params: { name_key: @squad.name_key }, headers: STREAM

    assert_response :success
    assert_equal "confirmed", @squad.reload.name_review
    assert_not_equal @squad.name, Game::Squads::DisplayName.for(@squad, @player)
  end

  test "a name that changed since the staff saw it shows as a stale row and is not decided" do
    sign_in(@moderator)

    post staff_queue_name_keep_path(locale: :en, token: @squad.token), params: { name_key: "oldkey" }, headers: STREAM

    assert_response :success
    assert_equal "flagged", @squad.reload.name_review
    assert_select "turbo-stream[action=replace][target=?]", "staff-queue-row-#{@squad.token}" do
      assert_select "li.staff-queue__row--stale", text: /This name changed since you looked at it\./
      assert_select "button", false
    end
  end

  test "the list asked outside its frame goes back home" do
    sign_in(@moderator)

    get staff_queue_path(locale: :en)

    assert_redirected_to home_path(locale: :en)
  end

  test "refusing with a wrong key is stale and leaves the name undecided" do
    sign_in(@moderator)

    post staff_queue_name_decline_path(locale: :en, token: @squad.token), params: { name_key: "wrong" }, headers: STREAM

    assert_select "li.staff-queue__row--stale"
    assert_equal "flagged", @squad.reload.name_review
  end

  test "a decision with no turbo stream goes back without raising" do
    sign_in(@moderator)

    post staff_queue_name_keep_path(locale: :en, token: @squad.token), params: { name_key: @squad.name_key }

    assert_response :see_other
    assert_equal "clear", @squad.reload.name_review
  end

  [ [ :keep, "clear" ], [ :decline, "confirmed" ] ].each do |decision, review|
    test "#{decision} on a flagged and reported squad closes its reports and leaves the queue" do
      reporter = create_player(steam_id: next_squad_steam_id)
      leader = Accounts::PlayerById.call(@squad.leader_id)
      Accounts::ReportPlayer.new.call(reporter:, reported: leader, reason: "inappropriate_name", subject_kind: "squad_name", subject_token: @squad.token, subject_text: @squad.name).value!
      assert_equal 2, StaffQueue.count
      sign_in(@moderator)

      post public_send(:"staff_queue_name_#{decision}_path", locale: :en, token: @squad.token), params: { name_key: @squad.name_key }, headers: STREAM

      assert_equal review, @squad.reload.name_review
      assert_equal 1, StaffQueue.count
      assert_equal [ :profile_reported ], StaffQueue.call.items.map(&:kind)
    end

    test "#{decision} on a clear name that is only reported decides it and leaves the queue" do
      @squad.update_columns(name_review: "clear", name_review_at: nil)
      reporter = create_player(steam_id: next_squad_steam_id)
      leader = Accounts::PlayerById.call(@squad.leader_id)
      Accounts::ReportPlayer.new.call(reporter:, reported: leader, reason: "inappropriate_name", subject_kind: "squad_name", subject_token: @squad.token, subject_text: @squad.name).value!
      assert_equal [ :squad_reported, :profile_reported ].sort, StaffQueue.call.items.map(&:kind).sort
      sign_in(@moderator)

      post public_send(:"staff_queue_name_#{decision}_path", locale: :en, token: @squad.token), params: { name_key: @squad.name_key }, headers: STREAM

      assert_equal review, @squad.reload.name_review
      assert_equal [ :profile_reported ], StaffQueue.call.items.map(&:kind)
    end

    test "#{decision} on an unchecked name decides it" do
      @squad.update_columns(name_review: "unchecked")
      sign_in(@moderator)

      post public_send(:"staff_queue_name_#{decision}_path", locale: :en, token: @squad.token), params: { name_key: @squad.name_key }, headers: STREAM

      assert_equal review, @squad.reload.name_review
    end

    test "#{decision} on a name no longer waiting or a gone squad refreshes the list instead of a stale row" do
      sign_in(@moderator)
      @squad.update_columns(name_review: "pending")

      post public_send(:"staff_queue_name_#{decision}_path", locale: :en, token: @squad.token), params: { name_key: @squad.name_key }, headers: STREAM
      assert_select "turbo-stream[target=staff-queue-items]"
      assert_select ".staff-queue__row--stale", false

      post public_send(:"staff_queue_name_#{decision}_path", locale: :en, token: "z" * 24), params: { name_key: "x" }, headers: STREAM
      assert_select "turbo-stream[target=staff-queue-items]"
      assert_select ".staff-queue__row--stale", false
    end
  end

  test "the badge stops at 99+ while the label stays exact" do
    assert_equal "99+", Nokogiri::HTML5.fragment(ApplicationController.render(partial: "staff_queues/count", locals: { count: 120 })).text.strip
    assert_includes ApplicationController.render(partial: "staff_queues/label", locals: { count: 120 }), "To review, 120 items"
  end
end
