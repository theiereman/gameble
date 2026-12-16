require "test_helper"

class Game::RecordPersonalMessageSeenTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 16, 10)

  setup do
    @hugo = accounts_players(:player)
    @template = Game::PersonalTemplates.library(:new_player, :direction, locale: :fr).first
  end

  def record(player = @hugo, situation: :new_player, register: :direction, mechanism: @template.first, now: NOW)
    Game::RecordPersonalMessageSeen.new.call(player:, situation:, register:, mechanism:, now:)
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

  test "seeing it in a later window is a new sight" do
    record
    record(now: NOW + 1.day)

    assert_equal 2, Game::PersonalMessageView.count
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
