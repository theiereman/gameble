require "test_helper"

class Accounts::HandleReportsTest < ActiveSupport::TestCase
  setup { @leader = accounts_players(:player) }

  def name_report(token, number)
    Accounts::Report.create!(reporter: Accounts::Player.create!(steam_id: "7656119796070#{number.to_s.rjust(4, "0")}"), reported: @leader, reason: "inappropriate_name",
      subject_kind: "squad_name", subject_token: token, subject_text: "Nom")
  end

  test "it closes the open reports of one subject, leaves the others, and publishes nothing" do
    first = name_report("a" * 24, 1)
    other = name_report("b" * 24, 2)

    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      assert_equal 1, Accounts::HandleReports.new.call(subject_kind: "squad_name", subject_token: "a" * 24).value!
    end
    assert_not_nil first.reload.handled_at
    assert_nil other.reload.handled_at
    assert_equal 0, Accounts::HandleReports.new.call(subject_kind: "squad_name", subject_token: "a" * 24).value!
  end

  test "a profile or a blank subject is refused" do
    assert_equal :invalid_subject, Accounts::HandleReports.new.call(subject_kind: "profile", subject_token: "a" * 24).failure
    assert_equal :invalid_subject, Accounts::HandleReports.new.call(subject_kind: "squad_name", subject_token: nil).failure
  end
end
