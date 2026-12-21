module Accounts
  class FoldServiceNote < ApplicationOperation
    NOTE_ID = /\A(window:\d{1,12}|exceptional:[1-9A-Za-z]{1,40})\z/

    # An exceptional note comes back between daily ones, so more than the last fold is kept.
    KEPT = 6

    def call(player_id:, note_id:, folded:)
      step require_note(note_id)

      transaction do
        player = Player.in_good_standing.lock("FOR NO KEY UPDATE").find_by(id: player_id)
        next false unless player

        others = player.folded_notes - [ note_id ]
        player.update_columns(folded_notes: folded ? (others + [ note_id ]).last(KEPT) : others)
      end
    end

    private
      def require_note(note_id)
        NOTE_ID.match?(note_id.to_s) ? Success(note_id) : Failure(:invalid_note)
      end
  end
end
