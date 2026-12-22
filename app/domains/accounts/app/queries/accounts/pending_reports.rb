module Accounts
  # The reports awaiting staff, one row per subject: a profile, a squad name, a custom set name or a message.
  module PendingReports
    Row = Data.define(:player, :subject_kind, :subject_token, :subject_text, :counts, :total, :latest_at) do
      def profile? = subject_kind == "profile"
    end

    def self.subjects
      latest = Report.unhandled.joins(:reported).merge(reportable_players)
        .group(:reported_id, :subject_kind, :subject_token)
        .select("reported_id, subject_kind, subject_token, MAX(accounts_reports.created_at) AS latest_report_at")
      Report.from(latest, :accounts_reports).order("accounts_reports.latest_report_at DESC", reported_id: :desc, subject_token: :asc)
    end

    def self.rows(subjects)
      subjects = subjects.to_a
      players = Player.where(id: subjects.map(&:reported_id)).index_by(&:id)
      open = Report.unhandled.where(reported_id: players.keys).order(:created_at).to_a.group_by { [ it.reported_id, it.subject_kind, it.subject_token ] }
      subjects.filter_map do |subject|
        reports = open[[ subject.reported_id, subject.subject_kind, subject.subject_token ]] or next
        counts = Report.reasons.keys.index_with { |reason| reports.count { it.reason == reason } }
        Row.new(player: players.fetch(subject.reported_id), subject_kind: subject.subject_kind, subject_token: subject.subject_token,
          subject_text: reports.last.subject_text, counts:, total: reports.size, latest_at: reports.last.created_at)
      end
    end

    def self.size
      subjects.count
    end

    def self.reportable_players
      Player.where("accounts_reports.subject_kind = 'squad_name' OR (accounts_players.deleted_at IS NULL AND accounts_players.banned_at IS NULL)")
    end
    private_class_method :reportable_players
  end
end
