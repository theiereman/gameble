class ReleaseNotesController < ApplicationController
  include ListPages

  def index
    authorize :release_note, :index?
    @pagy, @release_notes = list_page(Accounts::ReleaseNotes.published(running: running_release))
  end
end
