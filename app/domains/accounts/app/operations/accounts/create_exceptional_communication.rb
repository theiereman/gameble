module Accounts
  class CreateExceptionalCommunication < ApplicationOperation
    include ExceptionalCommunicationWriting

    def call(staff:, text_fr:, text_en:, published: false, starts_on: nil, ends_on: nil, repeat_every_days: nil, repeat_for_days: nil, repeat_until: nil)
      texts = step validate_texts(text_fr:, text_en:)
      schedule = step validate_schedule(starts_on:, ends_on:, repeat_every_days:, repeat_for_days:, repeat_until:)

      transaction do
        communication = ExceptionalCommunication.create!(**texts, **schedule, published_at: (Time.current if published))
        step publish_change(ExceptionalCommunicationCreated.new(data: { communication_id: communication.id, staff_id: staff.id, published: }))
        communication
      end
    end
  end
end
