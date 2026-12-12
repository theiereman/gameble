require "support/singleton_stub"

# Release notes, what GitHub and Claude answer about a release, and stand-ins for those calls.
module ReleaseNoteStubs
  include SingletonStub

  def release_changes(**attributes) = Accounts::ReleaseChanges.new(**attributes)
  def condensed_changes(changes, answer) = Accounts::CondensedChanges.new(changes, answer)
  def stubbing_condense(replacement, &) = stub_singleton(Accounts::ClaudeWriter, :condense, replacement, &)
  def stubbing_translate(replacement, &) = stub_singleton(Accounts::ClaudeWriter, :translate, replacement, &)
  def release_note_count = Accounts::ReleaseNote.count
  def release_note_read?(note, player) = Accounts::ReleaseNoteRead.exists?(release_note_id: note.id, player_id: player.id)
  def release_note_read_count = Accounts::ReleaseNoteRead.count
  def release_note_reader_ids = Accounts::ReleaseNoteRead.pluck(:player_id)
  def stubbing_wording_translations(replacement, &) = stub_singleton(Accounts::ClaudeWriter, :translate_wordings, replacement, &)

  # Sets the adapter GitHub is read through; answers the one it replaces.
  def swap_release_changes_adapter(adapter)
    Accounts::GithubReleaseChanges.connection_adapter.tap { Accounts::GithubReleaseChanges.connection_adapter = adapter }
  end

  def stubbing_release_changes(replacement, &) = stub_singleton(Accounts::GithubReleaseChanges, :for, replacement, &)
end
