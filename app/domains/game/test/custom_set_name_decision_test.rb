require "test_helper"
require "support/custom_sets"
require_relative "../../accounts/test/support/player_records"

class Game::CustomSetNameDecisionTest < ActiveSupport::TestCase
  include CustomSets
  include PlayerRecords

  setup do
    @owner = accounts_players(:player)
    @staff = accounts_players(:moderator)
    @custom_set = create_custom_set(@owner, name: "Name")
    Game::ShowCustomSet.new.call(player: @owner, token: @custom_set.token).value!
    report
  end

  def report(reporter: accounts_players(:administrator))
    subject = Game::CustomSetNameForReport.call(reporter, @owner, @custom_set.token).value!
    Accounts::ReportPlayer.new.call(reporter:, reported: subject.player, reason: "inappropriate_name",
      subject_kind: "custom_set_name", subject_token: subject.token, subject_text: subject.text).value!
  end

  def decide(operation, staff: @staff, name: "Name") = operation.new.call(staff:, token: @custom_set.token, name:)
  def open_reports = Accounts::PendingReports.size
  def shown? = !Game::SharedCustomSets.find(@owner, @custom_set.token).nil?

  test "a kept name stays shown and its reports close" do
    decide(Game::KeepCustomSetName).value!

    assert shown?
    assert_equal 0, open_reports
    assert_equal 1, Rails.configuration.event_store.read.of_type(Game::CustomSetNameKept).count
  end

  test "a refused name makes the set private, deletes nothing and closes its reports" do
    assert_no_difference -> { custom_set_count + custom_set_game_count } do
      decide(Game::RefuseCustomSetName).value!
    end

    assert_not shown?
    assert_equal 0, open_reports
    assert_equal 1, Rails.configuration.event_store.read.of_type(Game::CustomSetNameRefused).count
  end

  test "a name changed since it was seen, or a player who is not staff, decides nothing" do
    [ Game::KeepCustomSetName, Game::RefuseCustomSetName ].each do |operation|
      assert_equal :name_changed, decide(operation, name: "Old name").failure
      assert_equal :staff_required, decide(operation, staff: @owner).failure
    end

    assert shown?
    assert_equal 1, open_reports
  end

  test "deleting a reported set closes its reports" do
    Game::DeleteCustomSet.new.call(player: @owner, token: @custom_set.token).value!

    assert_equal 0, open_reports
    assert_equal :custom_set_not_found, decide(Game::RefuseCustomSetName).failure
  end

  test "a set the reporter cannot see has no name to report" do
    force_visibility(@owner, "private")

    assert_equal :custom_set_not_found, Game::CustomSetNameForReport.call(accounts_players(:administrator), @owner, @custom_set.token).failure
  end
end
