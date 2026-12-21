require "test_helper"
require_relative "support/exceptional_communication_records"

class Accounts::DismissExceptionalCommunicationTest < ActiveSupport::TestCase
  include ExceptionalCommunicationRecords

  setup do
    @administrator = accounts_players(:administrator)
  end

  def dismiss(communication) = Accounts::DismissExceptionalCommunication.new.call(staff: @administrator, communication:)
  def stream = Rails.configuration.event_store.read.stream(Accounts::ExceptionalCommunication.stream_name).to_a

  test "a dismissed draft leaves the drafts to read and the count, publishing one event" do
    draft = create_generated_draft
    assert_equal 1, Accounts::ExceptionalCommunications.awaiting_validation_count

    assert_difference -> { stream.size }, 1 do
      dismiss(draft).value!
    end

    assert_equal 0, Accounts::ExceptionalCommunications.awaiting_validation_count
    assert_empty Accounts::ExceptionalCommunications.awaiting_validation
    assert_kind_of Accounts::ExceptionalCommunicationDismissed, stream.last
    assert_equal({ communication_id: draft.id, staff_id: @administrator.id }, stream.last.data)
  end

  test "a published or already dismissed communication is refused without an event" do
    published = create_generated_draft
    Accounts::PublishExceptionalCommunication.new.call(staff: @administrator, communication: published).value!
    dismissed = create_generated_draft
    dismiss(dismissed).value!

    assert_no_difference -> { stream.size } do
      assert_equal :communication_already_published, dismiss(published).failure
      assert_equal :communication_already_dismissed, dismiss(dismissed).failure
      assert_equal :communication_not_found, dismiss(nil).failure
    end
  end

  test "a generated communication published then withdrawn is not awaiting" do
    draft = create_generated_draft
    Accounts::PublishExceptionalCommunication.new.call(staff: @administrator, communication: draft).value!
    Accounts::WithdrawExceptionalCommunication.new.call(staff: @administrator, communication: draft).value!

    assert_equal 0, Accounts::ExceptionalCommunications.awaiting_validation_count
    assert_predicate draft.reload.dismissed_at, :present?
  end

  test "a manual communication withdrawn is not marked dismissed" do
    manual = create_manual_communication
    Accounts::PublishExceptionalCommunication.new.call(staff: @administrator, communication: manual).value!
    Accounts::WithdrawExceptionalCommunication.new.call(staff: @administrator, communication: manual).value!

    assert_nil manual.reload.dismissed_at
  end

  test "a dismissed draft keeps its event, so the fallback is neither offered nor drafted again" do
    event = "season_published:3"
    dismiss(create_generated_draft(event:)).value!

    assert Accounts::ExceptionalCommunications.drafted?(event)
    assert_equal :announcement_already_drafted, Accounts::DraftFallbackCommunication.new.call(staff: @administrator, event:).failure
  end
end
