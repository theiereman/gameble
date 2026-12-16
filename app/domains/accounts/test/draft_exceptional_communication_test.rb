require "test_helper"
require "support/claude_writer_stubs"
require_relative "support/exceptional_communication_records"

class Accounts::DraftExceptionalCommunicationTest < ActiveSupport::TestCase
  include ClaudeWriterStubs
  include ExceptionalCommunicationRecords

  FACTS = { event: "season_published", season_number: 2, cards: 12_434 }.freeze
  EVENT = "season_published:2".freeze

  setup { with_anthropic_key }

  def draft(answer, event = EVENT)
    fake = FakeClaude.new(answer)
    stub_singleton(Accounts::AnnouncementDrafter, :client, -> { fake }) { Accounts::DraftExceptionalCommunication.new.call(facts: FACTS, event:) }
  end

  test "the drafter's texts are stored unpublished and generated, publishing the drafted event" do
    communication = draft({ "french" => "Saison 2", "english" => "Season 2" }.to_json).value!

    assert communication.generated?
    assert_equal EVENT, communication.event
    assert_not communication.published?
    assert_equal [ "Saison 2", "Season 2" ], [ communication.text_fr, communication.text_en ]
    event = Rails.configuration.event_store.read.stream(Accounts::ExceptionalCommunication.stream_name).last
    assert_kind_of Accounts::ExceptionalCommunicationDrafted, event
    assert_equal({ communication_id: communication.id }, event.data)
  end

  test "no answer fails with a code and stores nothing" do
    assert_no_difference -> { Accounts::ExceptionalCommunication.count } do
      assert_equal :draft_unavailable, draft("[]").failure
    end
  end

  test "the model is asked before any transaction opens" do
    asked_in_transaction = nil
    stub_singleton(Accounts::AnnouncementDrafter, :draft, ->(_facts) { asked_in_transaction = ActiveRecord::Base.connection.open_transactions > 1; nil }) do
      Accounts::DraftExceptionalCommunication.new.call(facts: FACTS, event: EVENT)
    end

    assert_equal false, asked_in_transaction
  end

  test "the facts sent hold nothing but what the job gave" do
    fake = FakeClaude.new({ "french" => "Saison 2", "english" => "Season 2" }.to_json)
    stub_singleton(Accounts::AnnouncementDrafter, :client, -> { fake }) { Accounts::DraftExceptionalCommunication.new.call(facts: FACTS, event: EVENT) }

    assert_equal "Event facts:\n#{JSON.generate(FACTS.deep_stringify_keys)}", fake.requests.sole[:messages].sole[:content]
  end

  test "staff publishing the draft puts it on the hub and takes it off the awaiting list" do
    draft = draft({ "french" => "Saison 2", "english" => "Season 2" }.to_json).value!
    assert_equal [ draft ], Accounts::ExceptionalCommunications.awaiting_validation
    assert_equal 1, Accounts::ExceptionalCommunications.awaiting_validation_count
    assert_nil Accounts::ExceptionalCommunications.active_at(Time.current)

    Accounts::PublishExceptionalCommunication.new.call(staff: accounts_players(:administrator), communication: draft).value!

    assert_equal draft, Accounts::ExceptionalCommunications.active_at(Time.current)
    assert_equal 0, Accounts::ExceptionalCommunications.awaiting_validation_count
  end

  ANSWER = { "french" => "Saison 2", "english" => "Season 2" }.to_json

  test "past the day's limit the model is not asked and nothing is stored" do
    with_announcement_daily_limit("2")
    2.times { |number| draft(ANSWER, "season_published:#{number + 10}").value! }

    fake = FakeClaude.new(ANSWER)
    result = stub_singleton(Accounts::AnnouncementDrafter, :client, -> { fake }) { Accounts::DraftExceptionalCommunication.new.call(facts: FACTS, event: EVENT) }

    assert_equal :announcement_limit_reached, result.failure
    assert_empty fake.requests
    assert_equal 2, Accounts::ExceptionalCommunication.count
  end

  test "the limit resets with the next UTC day" do
    with_announcement_daily_limit("1")
    travel_to(Time.utc(2026, 12, 16, 23, 30)) do
      draft(ANSWER).value!
      assert_equal :announcement_limit_reached, draft(ANSWER, "season_published:3").failure
    end

    travel_to(Time.utc(2026, 12, 17, 0, 5)) { assert draft(ANSWER, "season_published:3").success? }
  end

  test "hand-written fallbacks and staff communications do not count against the limit" do
    with_announcement_daily_limit("1")
    create_manual_communication
    Accounts::DraftFallbackCommunication.new.call(staff: accounts_players(:administrator), event: "season_published:1").value!

    assert draft(ANSWER).success?
  end

  test "an event that already has a draft is not drafted again and the model is not asked" do
    draft(ANSWER).value!
    fake = FakeClaude.new(ANSWER)
    result = stub_singleton(Accounts::AnnouncementDrafter, :client, -> { fake }) { Accounts::DraftExceptionalCommunication.new.call(facts: FACTS, event: EVENT) }

    assert_equal :announcement_already_drafted, result.failure
    assert_empty fake.requests
    assert_equal 1, Accounts::ExceptionalCommunication.count
  end

  test "a draft that lands between the check and the insert is the same failure" do
    stub_singleton(Accounts::ExceptionalCommunications, :drafted?, ->(_event) { false }) do
      draft(ANSWER).value!
      assert_equal :announcement_already_drafted, draft(ANSWER).failure
    end
    assert_equal 1, Accounts::ExceptionalCommunication.count
  end

  test "the switch stops generation" do
    with_announcement_daily_limit("off")

    assert_equal :announcement_generation_off, draft(ANSWER).failure
    assert_equal 0, Accounts::ExceptionalCommunication.count
  end
end
