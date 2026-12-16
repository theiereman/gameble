module Accounts
  class EditExceptionalCommunication < ApplicationOperation
    include ExceptionalCommunicationWriting

    def call(staff:, communication:, text_fr:, text_en:, starts_on: nil, ends_on: nil, repeat_every_days: nil, repeat_for_days: nil, repeat_until: nil)
      communication = step require_communication(communication)
      texts = step validate_texts(text_fr:, text_en:)
      schedule = step validate_schedule(starts_on:, ends_on:, repeat_every_days:, repeat_for_days:, repeat_until:)

      transaction do
        communication.lock!
        communication.update!(**texts, **schedule)
        step publish_change(ExceptionalCommunicationEdited.new(data: { communication_id: communication.id, staff_id: staff.id }))
        communication
      end
    end
  end
end
