require "test_helper"

class Accounts::ReportPlayerTest < ActiveSupport::TestCase
  setup do
    @reporter = accounts_players(:player)
    @reported = accounts_players(:moderator)
  end

  def report(reason = "cheating", reporter: @reporter, reported: @reported)
    Accounts::ReportPlayer.new.call(reporter:, reported:, reason:)
  end

  def player_with_steam_id(number)
    Accounts::Player.create!(steam_id: "7656119796030#{number.to_s.rjust(4, "0")}")
  end

  test "it stores one report per reason, naming the reporter and the reported" do
    Accounts::Report.reasons.each_key do |reason|
      reported = player_with_steam_id(Accounts::Report.count + 1)
      result = report(reason, reported:)

      assert result.success?
      assert_equal [ @reporter, reported, reason ], result.value!.then { |r| [ r.reporter, r.reported, r.reason ] }
    end
    assert_equal 4, Accounts::Report.count
  end

  [ nil, "", "spam", "Cheating", 1, [ "cheating" ] ].each do |reason|
    test "#{reason.inspect} is refused and stores nothing" do
      assert_equal Dry::Monads::Failure(:invalid_reason), report(reason)
      assert_equal 0, Accounts::Report.count
    end
  end

  test "a report of oneself, of nobody or by nobody is refused" do
    assert_equal Dry::Monads::Failure(:cannot_report_self), report(reported: @reporter)
    assert_equal Dry::Monads::Failure(:player_not_found), report(reported: nil)
    assert_equal Dry::Monads::Failure(:player_not_found), report(reported: Accounts::Player.new)
    assert_equal Dry::Monads::Failure(:player_required), report(reporter: nil)
    assert_equal Dry::Monads::Failure(:player_required), report(reporter: accounts_players(:banned))
    assert_equal 0, Accounts::Report.count
  end

  test "a repeat succeeds and adds nothing, keeping the first reason" do
    first = report("cheating").value!

    assert_no_difference "Accounts::Report.count" do
      assert_equal first, report("harassment").value!
    end
    assert_equal "cheating", first.reload.reason
  end

  test "a player reports at most five players a day" do
    Accounts::ReportPlayer::LIMIT.times { |n| assert report(reported: player_with_steam_id(n + 10)).success? }
    sixth = player_with_steam_id(99)

    assert_equal Dry::Monads::Failure(:rate_limited), report(reported: sixth)
    assert_equal Accounts::ReportPlayer::LIMIT, Accounts::Report.count

    # A repeat of a report already made still answers the same.
    assert report(reported: Accounts::Report.first.reported).success?

    travel 25.hours do
      assert report(reported: sixth).success?
    end
  end

  test "the limit is per reporter" do
    Accounts::ReportPlayer::LIMIT.times { |n| report(reported: player_with_steam_id(n + 10)) }

    assert report(reporter: accounts_players(:administrator)).success?
  end

  test "a custom set or squad name reported again reopens only once it has been renamed" do
    %w[custom_set_name squad_name].each do |subject_kind|
      file = ->(text) do
        Accounts::ReportPlayer.new.call(reporter: @reporter, reported: @reported, reason: "inappropriate_name",
          subject_kind:, subject_token: "1" * 24, subject_text: text).value!
      end
      first = file.call("Old")
      first.update_columns(handled_at: Time.current)

      assert_not_nil file.call("Old").handled_at, subject_kind
      assert_equal [ first.id, "New", nil ], file.call("New").then { [ it.id, it.subject_text, it.handled_at ] }, subject_kind
    end
  end

  test "the database refuses a reason the enum does not know" do
    report
    assert_raises(ActiveRecord::StatementInvalid) { Accounts::Report.first.update_column(:reason, "spam") }
  end

  test "a failure has a message in both locales" do
    %i[invalid_reason player_not_found cannot_report_self rate_limited].each do |code|
      %i[fr en].each do |locale|
        I18n.with_locale(locale) { assert_predicate Accounts::ReportPlayer.failure_message(code), :present?, "#{code} #{locale}" }
      end
    end
  end


  def report_name(token: "n" * 24, text: "Garde Noire", reporter: @reporter) =
    Accounts::ReportPlayer.new.call(reporter:, reported: @reported, reason: "inappropriate_name", subject_kind: "squad_name", subject_token: token, subject_text: text)

  test "a player reports a squad name and the same leader's profile the same day, both stored and the event published" do
    assert report_name.success?
    assert report("cheating").success?

    assert_equal [ [ "profile", nil, nil ], [ "squad_name", "n" * 24, "Garde Noire" ] ],
      Accounts::Report.order(:id).map { [ it.subject_kind, it.subject_token, it.subject_text ] }.sort_by(&:first)
    assert_equal 2, Rails.configuration.event_store.read.of_type(Accounts::PlayerReported).count
  end

  test "a squad renamed after a report can be reported again under its new name, reopening the reporter's row" do
    first = report_name.value!
    first.update!(handled_at: Time.current)

    assert_no_difference "Accounts::Report.count" do
      assert_equal first, report_name(text: "Garde Rouge").value!
    end
    assert_equal [ nil, "Garde Rouge" ], first.reload.then { [ it.handled_at, it.subject_text ] }
    assert_equal 2, Rails.configuration.event_store.read.of_type(Accounts::PlayerReported).count
  end

  test "a repeat of the same squad name adds nothing, another squad's name adds a report, and the text is cut at 1000 characters" do
    first = report_name.value!

    assert_no_difference "Accounts::Report.count" do
      assert_equal first, report_name.value!
    end
    assert_difference "Accounts::Report.count", 1 do
      assert report_name(token: "m" * 24, text: "x" * 1200).success?
    end
    assert_equal 1000, Accounts::Report.find_by(subject_token: "m" * 24).subject_text.length
  end

  test "an unknown subject kind, a squad name without token or text and a profile with a token are refused" do
    call = ->(**subject) { Accounts::ReportPlayer.new.call(reporter: @reporter, reported: @reported, reason: "other", **subject).failure }

    assert_equal :invalid_subject, call.(subject_kind: "wall")
    assert_equal :invalid_subject, call.(subject_kind: "squad_name", subject_token: nil, subject_text: "x")
    assert_equal :invalid_subject, call.(subject_kind: "squad_name", subject_token: "t" * 24, subject_text: "")
    assert_equal :invalid_subject, call.(subject_kind: "profile", subject_token: "t" * 24, subject_text: "x")
    assert_equal 0, Accounts::Report.count
  end

  test "the daily limit counts profile and squad name reports together" do
    4.times { |n| assert report("cheating", reported: player_with_steam_id(n + 1)).success? }
    assert report_name.success?

    assert_equal :rate_limited, report_name(token: "z" * 24).failure
  end
end
