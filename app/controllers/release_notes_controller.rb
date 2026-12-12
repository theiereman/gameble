class ReleaseNotesController < ApplicationController
  include ListPages

  throttle_player to: 20, only: :view, path: -> { home_path }, alert: "release_notes.view.throttled"

  def index
    authorize :release_note, :index?
    @pagy, @release_notes = list_page(Accounts::ReleaseNotes.published(running: running_release))
  end

  def view
    authorize :release_note, :view?

    note = Accounts::ReleaseNotes.published(running: running_release).find { it.token == params[:token] } or raise ActiveRecord::RecordNotFound
    Accounts::SeeReleaseNote.new.call(player_id: current_player.id, release_note_id: note.id).value!
    head :no_content
  end
end
