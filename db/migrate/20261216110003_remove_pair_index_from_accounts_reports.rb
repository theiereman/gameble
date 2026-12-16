class RemovePairIndexFromAccountsReports < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    remove_index :accounts_reports, [ :reporter_id, :reported_id ], unique: true,
      name: "index_accounts_reports_on_reporter_id_and_reported_id", algorithm: :concurrently
  end
end
