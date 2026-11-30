class AddQuietAndPreparingToReleaseNoteStates < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :accounts_release_notes, equalities(%w[draft ready skipped]), name: "accounts_release_notes_state_check"
    add_check_constraint :accounts_release_notes, equalities(%w[preparing draft ready quiet skipped]),
      name: "accounts_release_notes_state_check", validate: false
  end

  private

  def equalities(states) = states.map { "state::text = '#{it}'::text" }.join(" OR ")
end
