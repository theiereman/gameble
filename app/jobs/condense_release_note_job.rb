class CondenseReleaseNoteJob < ReleaseNoteAssistantJob
  def perform(stream, token)
    version = Accounts::ReleaseNotes.by_token(token)&.release_version
    changes = version && Accounts::ReadPublishedChanges.new.call(version:).value_or(nil)
    return refuse(stream, :no_changes) if changes.nil? || changes.empty?

    condensed = Accounts::CondenseReleaseChanges.new.call(changes:).value_or(nil)
    return refuse(stream, :unavailable) unless condensed

    answer(stream, "condensed", condensed:)
  end
end
