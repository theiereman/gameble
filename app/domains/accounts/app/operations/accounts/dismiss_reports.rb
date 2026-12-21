module Accounts
  class DismissReports < ApplicationOperation
    def self.refusal(staff:, player:, subject_kind: "profile")
      return :staff_required unless ActingStaff.call(staff)
      return :player_not_found unless player.is_a?(Player) && player.persisted? && (subject_kind == "squad_name" || !player.deleted?)
      return :cannot_dismiss_self if player.id == staff.id

      :outranked unless subject_kind == "squad_name" || staff.outranks?(player)
    end

    def call(staff:, player:, subject_kind: "profile", subject_token: nil)
      step known_subject(subject_kind, subject_token)
      step permitted(staff, player, subject_kind)

      transaction do
        player.lock!("FOR NO KEY UPDATE")
        step permitted(staff, player, subject_kind)
        now = Time.current
        handled = Report.unhandled.where(reported: player).about(subject_kind, subject_token).update_all(handled_at: now, updated_at: now)
        step any_handled(handled)
        step publish(ReportsDismissed.new(data: { player_id: player.id, staff_id: staff.id, subject_kind:, subject_token: }), stream_name: "Accounts::Player$#{player.id}")
        ModerationAction.create!(kind: :dismissal, player:, staff:, created_at: now)
        handled
      end
    end

    private

    def known_subject(kind, token)
      Report::SUBJECT_KINDS.include?(kind) && (token.nil? || token.is_a?(String)) ? Success() : Failure(:invalid_subject)
    end

    def permitted(staff, player, subject_kind)
      code = self.class.refusal(staff:, player:, subject_kind:)
      code ? Failure(code) : Success()
    end

    def any_handled(count)
      count.positive? ? Success() : Failure(:no_open_reports)
    end
  end
end
