module Game
  class BackfillAvatarChoices < ApplicationOperation
    def call(now: Time.current)
      transaction do
        counts = chosen_by_player
        write(counts, now)
        step publish(AvatarChoicesBackfilled.new, stream_name: AvatarChoicesBackfilled::STREAM)
        counts.size
      end
    end

    private

    def chosen_by_player
      rows = Rails.configuration.event_store.read.of_type(AvatarChosen).map { it.data.fetch(:player_id) }
      rows.tally.slice(*Accounts::Player.where(id: rows.uniq).pluck(:id))
    end

    def write(counts, now)
      return if counts.empty?

      rows = counts.map { |player_id, count| { player_id:, avatar_choices: count, created_at: now, updated_at: now } }
      PlayerState.upsert_all(rows, unique_by: :player_id, record_timestamps: false,
        on_duplicate: Arel.sql("avatar_choices = excluded.avatar_choices"))
    end
  end
end
