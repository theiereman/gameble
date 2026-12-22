class ValidateCustomSetSharingChecks < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :game_custom_sets, name: "game_custom_sets_sharing_check"
    validate_check_constraint :accounts_reports, name: "accounts_reports_subject_kind_check"
  end
end
