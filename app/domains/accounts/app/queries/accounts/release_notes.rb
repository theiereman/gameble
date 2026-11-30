module Accounts
  module ReleaseNotes
    def self.newest_first
      ReleaseNote.all.sort_by(&:release_version).reverse
    end

    def self.by_token(token)
      ReleaseNote.find_by(token: token.to_s)
    end

    def self.by_version(version)
      ReleaseNote.find_by(version: version.to_s.strip)
    end

    def self.read_counts(notes)
      ReleaseNoteRead.where(release_note_id: notes.map(&:id)).group(:release_note_id).count
    end

    # The note production shows now: the newest ready one written for the running release or one before it.
    # A quiet note never shows on the hub; it only joins the history.
    def self.live(running:)
      published(running:).find(&:ready?)
    end

    # Every ready or quiet note written for the running release or one before it, newest first.
    def self.published(running:)
      return [] unless running

      ReleaseNote.where(state: ReleaseNote::PUBLISHED_STATES).select { it.release_version <= running }.sort_by(&:release_version).reverse
    end

    def self.unseen_by(player, running:)
      note = live(running:)
      note if note && player && !ReleaseNoteRead.exists?(release_note_id: note.id, player_id: player.id)
    end

    # The running release when no note was published for it nor marked as needing none.
    def self.missing(running:)
      running if running && !ReleaseNote.where(version: running.to_s, state: [ *ReleaseNote::PUBLISHED_STATES, "skipped" ]).exists?
    end
  end
end
