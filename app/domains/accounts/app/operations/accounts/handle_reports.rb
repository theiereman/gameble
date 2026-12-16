module Accounts
  # Closes the open reports about one subject, as a step of the operation that decided it; publishes nothing.
  class HandleReports < ApplicationOperation
    def call(subject_kind:, subject_token:)
      step named(subject_kind, subject_token)

      now = Time.current
      Report.unhandled.about(subject_kind, subject_token).update_all(handled_at: now, updated_at: now)
    end

    private

    def named(kind, token)
      Report::SUBJECT_KINDS.include?(kind) && kind != "profile" && token.is_a?(String) && token.present? ? Success() : Failure(:invalid_subject)
    end
  end
end
