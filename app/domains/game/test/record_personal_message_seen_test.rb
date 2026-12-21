require "test_helper"

class Game::RecordPersonalMessageSeenTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 16, 10)

  setup do
    @hugo = accounts_players(:player)
    @template = Game::PersonalTemplates.library(:new_player, :direction, locale: :fr).first
  end

  def record(player = @hugo, situation: :new_player, register: :direction, mechanism: @template.first, now: NOW, **options)
    Game::RecordPersonalMessageSeen.new.call(player:, situation:, register:, mechanism:, now:, **options)
  end

  def events = Rails.configuration.event_store.read.of_type([ Game::PersonalMessageSeen ]).to_a

  test "a seen message is remembered for that player with the time" do
    assert record.success?

    row = Game::PersonalMessageView.sole
    assert_equal [ @hugo.id, "new_player", "direction", @template.first, NOW ], [ row.player_id, row.situation, row.register, row.mechanism, row.seen_at ]
  end

  test "names given as strings, as the endpoint receives them, are accepted" do
    assert record(situation: "new_player", register: "direction").success?
  end

  test "one event is published, with ids and names only" do
    record

    assert_equal [ { player_id: @hugo.id, situation: :new_player, register: :direction, mechanism: @template.first } ], events.map(&:data)
  end

  test "seeing it again in the same window changes nothing" do
    record
    assert record(now: NOW + 5.hours).success?

    assert_equal 1, Game::PersonalMessageView.count
    assert_equal 1, events.size
  end

  test "the player row is locked before the window is checked, so beacons at once write one row and one event" do
    locked_with_rows = nil
    @hugo.define_singleton_method(:lock!) { |*| locked_with_rows ||= Game::PersonalMessageView.count; self }
    record
    record(@hugo.reload)

    assert_equal 0, locked_with_rows
    assert_equal 1, Game::PersonalMessageView.count
    assert_equal 1, events.size
  end

  test "seeing it in a later window is a new sight" do
    record
    record(now: NOW + 1.day)

    assert_equal 2, Game::PersonalMessageView.count
  end

  test "a view posted after midnight for the shown day is recorded inside that day" do
    shown = Time.utc(2026, 12, 16)
    assert record(window: shown.to_i, now: shown + 1.day + 30.seconds).success?

    assert_equal [ shown + 1.day - 1.second ], Game::PersonalMessageView.pluck(:seen_at)
    assert record(window: shown.to_i, now: shown + 1.day + 40.seconds).success?
    assert_equal 1, Game::PersonalMessageView.count
  end

  test "a view recorded inside the shown day keeps its own time" do
    record(window: Time.utc(2026, 12, 16).to_i, now: NOW)

    assert_equal [ NOW ], Game::PersonalMessageView.pluck(:seen_at)
  end

  test "a window that is not a day start, is in the future or is over two days old is refused" do
    day = Time.utc(2026, 12, 16)
    [ (day + 1.hour).to_i, (day + 1.day).to_i, (day - 3.days).to_i, "abc", "" ].each do |window|
      assert_equal :unknown_window, record(window:).failure, window.inspect
    end
    assert record(window: (day - 2.days).to_i).success?
    assert_equal 1, Game::PersonalMessageView.count
  end

  test "a message the library does not hold is refused and nothing is written" do
    [ { situation: :nobody }, { register: :cousin }, { mechanism: "invented" }, { situation: "x" * 300 }, { mechanism: nil } ].each do |given|
      assert_equal :unknown_message, record(**given).failure, given.inspect
    end

    assert_equal 0, Game::PersonalMessageView.count
    assert_empty events
  end

  test "a visitor sees nothing" do
    assert_equal :player_required, record(nil).failure
  end

  test "the purge removes what was seen over thirty days ago and keeps the rest" do
    record(now: NOW - 31.days)
    record(now: NOW - 29.days)

    assert_equal 1, Game::PurgePersonalMessageViews.new.call(now: NOW).value!
    assert_equal [ NOW - 29.days ], Game::PersonalMessageView.pluck(:seen_at)
  end

  test "the purge job empties every batch" do
    3.times { |day| record(now: NOW - (40 + day).days) }
    record

    stub_const(Game::PurgePersonalMessageViewsJob, :BATCH_SIZE, 2) { Game::PurgePersonalMessageViewsJob.perform_now }

    assert_equal [ NOW ], Game::PersonalMessageView.pluck(:seen_at)
  end
end
