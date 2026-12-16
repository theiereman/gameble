module Game
  # Remembers that a player saw a personal message; seeing it again in the same window changes nothing.
  class RecordPersonalMessageSeen < Operation
    def call(player:, situation:, register:, mechanism:, now: Time.current)
      player = step require_player(player)
      message = step known_message(situation, register, mechanism)
      window_start = PersonalMessageChoice.window_start(now)

      transaction do
        next :already_seen if seen_in_window?(player, message, window_start)

        PersonalMessageView.create!(player_id: player.id, **message.to_h, seen_at: now)
        step publish(PersonalMessageSeen.new(data: { player_id: player.id, **message.to_h }), stream_name: stream_name(player.id))
        :recorded
      end
    end

    private

    def known_message(situation, register, mechanism)
      message = PersonalMessageChoice::Mechanism.new(situation.to_s.to_sym, register.to_s.to_sym, mechanism.to_s)
      PersonalTemplates.known?(message.situation, message.register, message.mechanism) ? Success(message) : Failure(:unknown_message)
    end

    def seen_in_window?(player, message, window_start)
      PersonalMessageView.where(player_id: player.id, **message.to_h, seen_at: window_start..).exists?
    end
  end
end
