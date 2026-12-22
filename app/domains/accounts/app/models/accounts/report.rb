module Accounts
  class Report < ApplicationRecord
    self.table_name = "accounts_reports"

    enum :reason, ReportReasons::ALL.index_by(&:to_sym), validate: true

    belongs_to :reporter, class_name: "Accounts::Player"
    belongs_to :reported, class_name: "Accounts::Player"

    SUBJECT_KINDS = %w[profile squad_name trade_message custom_set_name].freeze
    TEXT_LENGTH = 1000

    validates :subject_kind, inclusion: { in: SUBJECT_KINDS }

    scope :unhandled, -> { where(handled_at: nil) }
    scope :about, ->(kind, token) { where(subject_kind: kind, subject_token: token) }
  end
end
