# Condenses a new release's commits with Claude and translates them into its note, then hands the note to the
# administrators as a draft; without Claude's answer the draft keeps the commits it was created with.
class PrepareReleaseNoteJob < ApplicationJob
  queue_as :default

  rescue_from(StandardError) do |error|
    finish(*arguments)
    raise error
  end

  def perform(staff, token)
    finish(staff, token, prepared_texts(token))
  end

  private

  def prepared_texts(token)
    version = Accounts::ReleaseNotes.by_token(token)&.release_version
    changes = version && Accounts::GithubReleaseChanges.for(version)
    condensed = Accounts::ClaudeWriter.condense(changes) if changes.present?
    translation = Accounts::ClaudeWriter.translate(title: condensed.title, body: condensed.body) if condensed&.fitting?
    translation && { title_fr: condensed.title, body_fr: condensed.body, title_en: translation[:title], body_en: translation[:body] }
  end

  def finish(staff, token, texts = nil)
    Accounts::FinishReleaseNotePreparation.new.call(staff:, release_note: Accounts::ReleaseNotes.by_token(token), texts:)
    Turbo::StreamsChannel.broadcast_refresh_to(BackOffice::ReleaseNotesController::LIST_STREAM)
  end
end
