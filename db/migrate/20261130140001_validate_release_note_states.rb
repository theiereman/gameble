class ValidateReleaseNoteStates < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :accounts_release_notes, name: "accounts_release_notes_state_check"
  end
end
