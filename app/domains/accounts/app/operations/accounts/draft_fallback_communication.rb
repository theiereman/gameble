module Accounts
  class DraftFallbackCommunication < ApplicationOperation
    include ExceptionalCommunicationWriting

    def call(staff:, event:)
      texts = step written_fallback(event)
      step not_yet_drafted(event)

      transaction do
        communication = ExceptionalCommunication.create!(text_fr: texts[:french], text_en: texts[:english], event:)
        step publish_change(ExceptionalCommunicationCreated.new(data: { communication_id: communication.id, staff_id: staff.id, published: false }))
        communication
      end
    rescue ActiveRecord::RecordNotUnique
      step Failure(:announcement_already_drafted)
    end

    private

    def written_fallback(event)
      AnnouncementEvents.fallback(event)&.then { Success(it) } || Failure(:unknown_announcement_event)
    end

    def not_yet_drafted(event)
      ExceptionalCommunications.drafted?(event) ? Failure(:announcement_already_drafted) : Success()
    end
  end
end
