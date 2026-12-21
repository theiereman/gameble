module Accounts
  class DismissExceptionalCommunication < ApplicationOperation
    include ExceptionalCommunicationWriting

    def call(staff:, communication:)
      communication = step require_communication(communication)

      transaction do
        communication.lock!
        step not_published(communication)
        step not_yet_dismissed(communication)
        communication.update!(dismissed_at: Time.current)
        step publish_change(ExceptionalCommunicationDismissed.new(data: { communication_id: communication.id, staff_id: staff.id }))
        communication
      end
    end

    private

    def not_published(communication)
      communication.published? ? Failure(:communication_already_published) : Success()
    end

    def not_yet_dismissed(communication)
      communication.dismissed_at ? Failure(:communication_already_dismissed) : Success()
    end
  end
end
