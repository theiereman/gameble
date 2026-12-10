module Game
  class RecordPastAvatarChoices < Operation
    def call(player:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        recorded = record(player)
        step publish(PastAvatarChoicesRecorded.new(data: { player_id: player.id, recorded: }), stream_name: stream_name(player.id))
        recorded
      end
    end

    private

    def record(player)
      choices = Rails.configuration.event_store.read.stream(stream_name(player.id)).of_type(AvatarChosen).to_a
      return 0 if choices.empty?

      rows = choices.map { { player_id: player.id, event_id: it.event_id, avatar: it.data[:avatar], created_at: it.timestamp } }
      AvatarChoice.insert_all(rows, unique_by: :event_id).length
    end
  end
end
