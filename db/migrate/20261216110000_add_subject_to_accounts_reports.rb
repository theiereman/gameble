class AddSubjectToAccountsReports < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts_reports, :subject_kind, :string, null: false, default: "profile", limit: 20
    add_column :accounts_reports, :subject_token, :string, limit: 24
    add_column :accounts_reports, :subject_text, :string, limit: 1000
    add_check_constraint :accounts_reports, "subject_kind = 'profile' OR subject_kind = 'squad_name' OR subject_kind = 'trade_message'",
      name: "accounts_reports_subject_kind_check", validate: false
  end
end
