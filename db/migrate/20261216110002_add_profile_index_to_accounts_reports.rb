class AddProfileIndexToAccountsReports < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :accounts_reports, [ :reporter_id, :reported_id ], unique: true, where: "subject_kind = 'profile'",
      name: "index_accounts_reports_on_reporter_and_reported_profile", algorithm: :concurrently
  end
end
