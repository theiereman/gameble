# Fetches a new release's commits from GitHub, drafts its note from them, then lets Claude condense and
# translate them when it can, and hands the note to the administrators as a draft; without Claude's answer
# the draft keeps the commits.
class PrepareReleaseNoteJob < ApplicationJob
  queue_as :external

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
    changes = version && Accounts::ReadPublishedChanges.new.call(version:).value_or(nil)
    return if changes.blank?

    claude_texts(changes) || commit_texts(changes)
  end

  def claude_texts(changes)
    return unless Accounts::WritingHelp.available?

    condensed = Accounts::CondenseReleaseChanges.new.call(changes:).value_or(nil)
    translation = translate(condensed) if condensed&.fitting?
    translation && { title_fr: condensed.title, body_fr: condensed.body, title_en: translation[:title], body_en: translation[:body] }
  end

  def translate(condensed)
    Accounts::TranslateReleaseText.new.call(title: condensed.title, body: condensed.body).value_or(nil)
  end

  def commit_texts(changes)
    { body_fr: draft_body(changes, :fr), body_en: draft_body(changes, :en) }
  end

  def draft_body(changes, locale)
    changes.draft_body(locale).truncate(Accounts::ReleaseNoteContent::BODY_LENGTH, separator: "\n", omission: "")
  end

  def finish(staff, token, texts = nil)
    Accounts::FinishReleaseNotePreparation.new.call(staff:, release_note: Accounts::ReleaseNotes.by_token(token), texts:)
    Turbo::StreamsChannel.broadcast_refresh_to(BackOffice::ReleaseNotesController::LIST_STREAM)
  end
end
