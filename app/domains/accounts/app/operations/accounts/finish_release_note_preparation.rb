module Accounts
  class FinishReleaseNotePreparation < ApplicationOperation
    include ReleaseNoteWriting

    def call(staff:, release_note:, texts: nil)
      note = step require_release_note(release_note)

      transaction do
        note.lock!
        step require_preparing(note)
        note.update!(state: "draft", **fitting(texts))
        step publish_change(ReleaseNoteStateChanged.new(data: { release_note_id: note.id, staff_id: staff.id, state: "draft" }))
        note
      end
    end

    private

    def require_preparing(note)
      note.preparing? ? Success(note) : Failure(:release_note_not_preparing)
    end

    def fitting(texts)
      return {} unless texts

      texts = ReleaseNote.clean(texts)
      ReleaseNote.fitting?(texts) ? texts : {}
    end
  end
end
