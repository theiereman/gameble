module Accounts
  class PublishExceptionalCommunication < ApplicationOperation
    include ExceptionalCommunicationWriting

    def call(staff:, communication:)
      communication = step require_communication(communication)

      transaction do
        communication.lock!
        step not_yet_published(communication)
        communication.update!(published_at: Time.current)
        step publish_change(ExceptionalCommunicationPublished.new(data: { communication_id: communication.id, staff_id: staff.id }))
        communication
      end
    end

    private

    def not_yet_published(communication)
      communication.published? ? Failure(:communication_already_published) : Success()
    end
  end
end
