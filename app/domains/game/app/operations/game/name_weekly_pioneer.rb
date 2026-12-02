module Game
  class NameWeeklyPioneer < Operation
    def call(player:, week_start:)
      player = step require_player(player)

      transaction do
        step name(player, week_start)
        step publish(WeeklyPioneerNamed.new(data: { player_id: player.id, week_start: week_start.iso8601 }), stream_name: stream_name(player.id))
      end
    end

    private

    def name(player, week_start)
      now = Time.current
      row = { player_id: player.id, week_start:, created_at: now, updated_at: now }
      WeeklyPioneer.insert_all([ row ], unique_by: :week_start, record_timestamps: false).rows.any? ? Success() : Failure(:already_named)
    end
  end
end
