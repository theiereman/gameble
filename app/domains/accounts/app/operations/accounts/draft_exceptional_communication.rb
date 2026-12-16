module Accounts
  class DraftExceptionalCommunication < ApplicationOperation
    include ExceptionalCommunicationWriting

    def call(facts:, event:)
      step within_spend_guard
      texts = step drafted_texts(facts)

      transaction do
        communication = ExceptionalCommunication.create!(text_fr: texts[:french], text_en: texts[:english], generated: true, event:)
        step publish_change(ExceptionalCommunicationDrafted.new(data: { communication_id: communication.id }))
        communication
      end
    end

    private

    def within_spend_guard
      (refusal = AnnouncementSpendGuard.refusal) ? Failure(refusal) : Success()
    end

    def drafted_texts(facts)
      AnnouncementDrafter.draft(facts)&.then { Success(it) } || Failure(:draft_unavailable)
    end
  end
end
