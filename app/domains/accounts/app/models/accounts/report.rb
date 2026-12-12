module Accounts
  class Report < ApplicationRecord
    self.table_name = "accounts_reports"

    enum :reason, ReportReasons::ALL.index_by(&:to_sym), validate: true

    belongs_to :reporter, class_name: "Accounts::Player"
    belongs_to :reported, class_name: "Accounts::Player"

    scope :unhandled, -> { where(handled_at: nil) }
  end
end
