module Accounts
  class PurgeReports < ApplicationOperation
    RETENTION = 1.year

    def call(now:, limit:)
      transaction do
        deleted = Report.where(id: expired(now - RETENTION).limit(limit).select(:id)).delete_all
        deleted + Report.where(id: texts_to_clear.limit(limit).select(:id)).update_all(subject_text: nil)
      end
    end

    private

    def expired(cutoff)
      Report.joins(:reported)
        .where("accounts_reports.handled_at < :cutoff OR accounts_players.deleted_at < :cutoff", cutoff:)
    end

    def texts_to_clear
      Report.joins(:reported).where.not(subject_text: nil)
        .where("accounts_reports.handled_at IS NOT NULL AND accounts_players.deleted_at IS NOT NULL")
    end
  end
end
