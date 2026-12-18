require "test_helper"

class Accounts::PendingReportsTest < ActiveSupport::TestCase
  setup do
    @alice = accounts_players(:player)
    @bob = accounts_players(:moderator)
    @carol = accounts_players(:administrator)
  end

  def stranger(number) = Accounts::Player.create!(steam_id: "7656119796034#{number.to_s.rjust(4, "0")}")

  def report(reported, reporter, reason, at:, handled: false)
    Accounts::Report.create!(reporter:, reported:, reason:, created_at: at, handled_at: (at if handled))
  end

  test "one row per player in good standing with open reports, the latest open report first, with the counts per reason" do
    reporters = (1..4).map { stranger(it) }
    report(@alice, reporters[0], "cheating", at: 3.hours.ago)
    report(@alice, reporters[1], "cheating", at: 2.hours.ago)
    report(@alice, reporters[2], "other", at: 5.hours.ago)
    report(@alice, reporters[3], "harassment", at: 10.minutes.ago, handled: true)
    report(@bob, reporters[0], "inappropriate_name", at: 1.hour.ago)
    report(@carol, reporters[0], "cheating", at: 1.minute.ago, handled: true)
    report(accounts_players(:banned), reporters[0], "cheating", at: 1.minute.ago)
    deleted = stranger(5)
    report(deleted, reporters[0], "cheating", at: 1.minute.ago)
    Accounts::DeletePlayer.new.call(player: deleted).value!

    players = Accounts::PendingReports.subjects
    rows = Accounts::PendingReports.rows(players)

    assert_equal [ @bob.id, @alice.id ], players.map(&:reported_id)
    assert_equal 2, players.count(:all)
    assert_equal 2, Accounts::PendingReports.size
    bob, alice = rows
    assert_equal({ "inappropriate_name" => 0, "cheating" => 2, "harassment" => 0, "other" => 1 }, alice.counts)
    assert_equal 3, alice.total
    assert_in_delta 2.hours.ago, alice.latest_at, 1
    assert_equal({ "inappropriate_name" => 1, "cheating" => 0, "harassment" => 0, "other" => 0 }, bob.counts)
    assert_equal 1, bob.total
  end

  test "a page of the queue is read in its order" do
    report(@alice, stranger(1), "cheating", at: 2.hours.ago)
    report(@bob, stranger(2), "cheating", at: 1.hour.ago)

    assert_equal [ @alice ], Accounts::PendingReports.rows(Accounts::PendingReports.subjects.offset(1).limit(1)).map(&:player)
  end

  test "a player whose reports were handled after the page was read is skipped" do
    report(@alice, stranger(1), "cheating", at: 2.hours.ago)
    report(@bob, stranger(2), "cheating", at: 1.hour.ago)
    page = Accounts::PendingReports.subjects.to_a

    Accounts::Report.where(reported: @bob).update_all(handled_at: Time.current)

    assert_equal [ @alice ], Accounts::PendingReports.rows(page).map(&:player)
  end

  test "a player whose reports were handled then reported anew after the page was read shows the fresh reports only" do
    report(@alice, stranger(1), "cheating", at: 2.hours.ago)
    report(@alice, stranger(2), "other", at: 90.minutes.ago)
    page = Accounts::PendingReports.subjects.to_a

    Accounts::Report.where(reported: @alice).update_all(handled_at: Time.current)
    fresh = report(@alice, stranger(3), "harassment", at: 1.minute.ago)

    row = Accounts::PendingReports.rows(page).sole
    assert_equal({ "inappropriate_name" => 0, "cheating" => 0, "harassment" => 1, "other" => 0 }, row.counts)
    assert_equal 1, row.total
    assert_equal fresh.created_at, row.latest_at
  end

  test "a page is read in two queries: the players and the reports, never one per row" do
    report(@alice, stranger(1), "cheating", at: 2.hours.ago)
    page = Accounts::PendingReports.subjects.to_a

    assert_queries_count(2) { Accounts::PendingReports.rows(page) }
  end

  test "an empty queue" do
    assert_empty Accounts::PendingReports.subjects
    assert_equal 0, Accounts::PendingReports.size
    assert_empty Accounts::PendingReports.rows(Accounts::PendingReports.subjects)
  end

  test "reports about different subjects of one player are separate rows, a squad name shown with its text as reported" do
    leader = @alice
    report(leader, stranger(1), "cheating", at: 3.hours.ago)
    Accounts::Report.create!(reporter: stranger(2), reported: leader, reason: "inappropriate_name", subject_kind: "squad_name", subject_token: "a" * 24,
      subject_text: "Nom abusif", created_at: 1.hour.ago)
    Accounts::Report.create!(reporter: stranger(3), reported: leader, reason: "inappropriate_name", subject_kind: "squad_name", subject_token: "a" * 24,
      subject_text: "Nom abusif", created_at: 30.minutes.ago)

    squad, profile = Accounts::PendingReports.rows(Accounts::PendingReports.subjects)

    assert_equal [ "squad_name", "Nom abusif", 2 ], [ squad.subject_kind, squad.subject_text, squad.total ]
    assert_equal [ "profile", nil, 1 ], [ profile.subject_kind, profile.subject_text, profile.total ]
    assert_equal 2, Accounts::PendingReports.size
  end

  test "a squad name reported against a banned leader stays in the queue while a banned player's profile reports do not" do
    @alice.update!(banned_at: 1.hour.ago)
    report(@alice, stranger(1), "cheating", at: 1.hour.ago)
    Accounts::Report.create!(reporter: stranger(2), reported: @alice, reason: "inappropriate_name", subject_kind: "squad_name", subject_token: "b" * 24, subject_text: "x")

    assert_equal [ "squad_name" ], Accounts::PendingReports.rows(Accounts::PendingReports.subjects).map(&:subject_kind)
  end

  test "a squad name reported against a leader whose account was deleted since stays in the queue" do
    Accounts::Report.create!(reporter: stranger(2), reported: @alice, reason: "inappropriate_name", subject_kind: "squad_name", subject_token: "b" * 24, subject_text: "x")
    report(@alice, stranger(1), "cheating", at: 1.hour.ago)
    @alice.update_columns(steam_id: nil, deleted_at: Time.current)

    assert_equal [ "squad_name" ], Accounts::PendingReports.rows(Accounts::PendingReports.subjects).map(&:subject_kind)
  end
end
