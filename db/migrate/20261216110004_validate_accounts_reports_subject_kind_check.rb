class ValidateAccountsReportsSubjectKindCheck < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :accounts_reports, name: "accounts_reports_subject_kind_check"
  end
end
