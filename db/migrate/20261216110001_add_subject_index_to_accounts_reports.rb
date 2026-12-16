class AddSubjectIndexToAccountsReports < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :accounts_reports, [ :reporter_id, :subject_kind, :subject_token ], unique: true, where: "subject_token IS NOT NULL",
      name: "index_accounts_reports_on_reporter_and_subject", algorithm: :concurrently
  end
end
