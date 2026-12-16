require "test_helper"
require "support/singleton_stub"

class Accounts::DraftFallbackCommunicationTest < ActiveSupport::TestCase
  include SingletonStub

  EVENT = "season_published:3".freeze

  def draft_fallback(event = EVENT)
    Accounts::DraftFallbackCommunication.new.call(staff: accounts_players(:administrator), event:)
  end

  test "the fallback pair becomes an unpublished draft that is not generated" do
    communication = draft_fallback.value!
    fallback = Accounts::AnnouncementEvents.fallback(EVENT)

    assert_equal [ fallback[:french], fallback[:english], EVENT ], [ communication.text_fr, communication.text_en, communication.event ]
    assert_not communication.published?
    assert_not communication.generated?
    assert_equal 0, Accounts::ExceptionalCommunications.awaiting_validation_count
  end

  test "the event is recorded as created by staff" do
    communication = draft_fallback.value!

    event = Rails.configuration.event_store.read.stream(Accounts::ExceptionalCommunication.stream_name).last
    assert_kind_of Accounts::ExceptionalCommunicationCreated, event
    assert_equal({ communication_id: communication.id, staff_id: accounts_players(:administrator).id, published: false }, event.data)
  end

  test "an event with a draft already is refused" do
    Accounts::ExceptionalCommunication.create!(text_fr: "Brouillon", text_en: "Draft", generated: true, event: EVENT)

    assert_equal :announcement_already_drafted, draft_fallback.failure
    assert_equal 1, Accounts::ExceptionalCommunication.count
  end

  test "an unregistered event is refused" do
    assert_equal :unknown_announcement_event, draft_fallback("market_opened:3").failure
    assert_equal :unknown_announcement_event, draft_fallback("").failure
  end

  test "a draft that lands between the check and the insert is the same failure" do
    staff = accounts_players(:administrator)
    Accounts::DraftFallbackCommunication.new.call(staff:, event: "season_published:1").value!

    result = stub_singleton(Accounts::ExceptionalCommunications, :drafted?, ->(_event) { false }) do
      Accounts::DraftFallbackCommunication.new.call(staff:, event: "season_published:1")
    end

    assert_equal :announcement_already_drafted, result.failure
    assert_equal 1, Accounts::ExceptionalCommunication.count
  end
end
