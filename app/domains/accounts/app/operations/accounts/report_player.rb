module Accounts
  class ReportPlayer < ApplicationOperation
    LIMIT = 5
    PERIOD = 1.day
    RENAMEABLE = %w[squad_name custom_set_name].freeze

    def call(reporter:, reported:, reason:, subject_kind: "profile", subject_token: nil, subject_text: nil)
      reporter = step require_reporter(reporter)
      reported = step require_reported(reporter, reported)
      reason = step check(reason)
      subject = step subject_of(subject_kind, subject_token, subject_text)

      transaction do
        # Serializes one reporter's reports so the daily limit cannot be raced.
        reporter.lock!
        existing = find(reporter, reported, subject)
        next existing if existing && !renamed_since(existing, subject)

        step within_limit(reporter)
        report = existing ? reopen(existing, reported, reason, subject) : Report.create!(reporter:, reported:, reason:, **subject)
        step publish(PlayerReported.new(data: { player_id: reported.id, subject_kind: subject[:subject_kind] }), stream_name: "Accounts::Player$#{reported.id}")
        report
      end
    rescue ActiveRecord::RecordNotUnique
      Success(find(reporter, reported, subject))
    end

    private

    def require_reporter(player)
      player.is_a?(Player) && player.persisted? && !player.banned? ? Success(player) : Failure(:player_required)
    end

    def require_reported(reporter, reported)
      return Failure(:player_not_found) unless reported.is_a?(Player) && reported.persisted?

      reported == reporter ? Failure(:cannot_report_self) : Success(reported)
    end

    def check(reason)
      return Failure(:invalid_reason) unless reason.is_a?(String) || reason.is_a?(Symbol)

      Report.reasons.key?(reason.to_s) ? Success(reason.to_s) : Failure(:invalid_reason)
    end

    def subject_of(kind, token, text)
      return Failure(:invalid_subject) unless Report::SUBJECT_KINDS.include?(kind)
      return Success({ subject_kind: kind, subject_token: nil, subject_text: nil }) if kind == "profile" && token.nil? && text.nil?
      return Failure(:invalid_subject) if kind == "profile" || !token.is_a?(String) || token.blank? || !text.is_a?(String) || text.blank?

      Success({ subject_kind: kind, subject_token: token, subject_text: text.truncate(Report::TEXT_LENGTH, omission: "") })
    end

    def find(reporter, reported, subject)
      if subject[:subject_kind] == "profile"
        Report.find_by(reporter:, reported:, subject_kind: "profile")
      else
        Report.find_by(reporter:, subject_kind: subject[:subject_kind], subject_token: subject[:subject_token])
      end
    end

    def renamed_since(existing, subject)
      RENAMEABLE.include?(subject[:subject_kind]) && existing.subject_text != subject[:subject_text]
    end

    def reopen(existing, reported, reason, subject)
      existing.update!(reported:, reason:, subject_text: subject[:subject_text], handled_at: nil, created_at: Time.current)
      existing
    end

    def within_limit(reporter)
      Report.where(reporter:, created_at: PERIOD.ago..).count < LIMIT ? Success() : Failure(:rate_limited)
    end
  end
end
