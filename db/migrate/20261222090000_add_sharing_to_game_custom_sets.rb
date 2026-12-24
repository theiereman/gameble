class AddSharingToGameCustomSets < ActiveRecord::Migration[8.1]
  def change
    add_column :game_custom_sets, :shared_at, :datetime
    add_column :game_custom_sets, :refused_name, :string
    add_check_constraint :game_custom_sets, "kind = 'custom' OR (shared_at IS NULL AND refused_name IS NULL)",
      name: "game_custom_sets_sharing_check", validate: false
    remove_check_constraint :accounts_reports, "subject_kind = 'profile' OR subject_kind = 'squad_name' OR subject_kind = 'trade_message'",
      name: "accounts_reports_subject_kind_check"
    add_check_constraint :accounts_reports, "subject_kind = 'profile' OR subject_kind = 'squad_name' OR subject_kind = 'trade_message' OR subject_kind = 'custom_set_name'",
      name: "accounts_reports_subject_kind_check", validate: false
  end
end
