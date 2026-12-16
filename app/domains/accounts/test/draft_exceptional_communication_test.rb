require "test_helper"
require "support/claude_writer_stubs"

class Accounts::DraftExceptionalCommunicationTest < ActiveSupport::TestCase
  include ClaudeWriterStubs

  FACTS = { event: "season_published", season_number: 2, cards: 12_434 }.freeze

  setup { with_anthropic_key }

  def draft(answer)
    fake = FakeClaude.new(answer)
    stub_singleton(Accounts::AnnouncementDrafter, :client, -> { fake }) { Accounts::DraftExceptionalCommunication.new.call(facts: FACTS) }
  end

  test "the drafter's texts are stored unpublished and generated, publishing the drafted event" do
    communication = draft({ "french" => "Saison 2", "english" => "Season 2" }.to_json).value!

    assert communication.generated?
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
      Accounts::DraftExceptionalCommunication.new.call(facts: FACTS)
    end

    assert_equal false, asked_in_transaction
  end

  test "the facts sent hold nothing but what the job gave" do
    fake = FakeClaude.new({ "french" => "Saison 2", "english" => "Season 2" }.to_json)
    stub_singleton(Accounts::AnnouncementDrafter, :client, -> { fake }) { Accounts::DraftExceptionalCommunication.new.call(facts: FACTS) }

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
end
