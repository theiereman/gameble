module Accounts
  class WithdrawExceptionalCommunication < ApplicationOperation
    include ExceptionalCommunicationWriting

    def call(staff:, communication:)
      communication = step require_communication(communication)

      transaction do
        communication.lock!
        step still_published(communication)
        communication.update!(published_at: nil, dismissed_at: (Time.current if communication.generated?))
        step publish_change(ExceptionalCommunicationWithdrawn.new(data: { communication_id: communication.id, staff_id: staff.id }))
        communication
      end
    end

    private

    def still_published(communication)
      communication.published? ? Success() : Failure(:communication_not_published)
    end
  end
end
