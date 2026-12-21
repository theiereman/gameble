module Game
  # Remembers that a player saw a personal message; seeing it again in the same window changes nothing.
  class RecordPersonalMessageSeen < Operation
    MAX_AGE = 2.days

    def call(player:, situation:, register:, mechanism:, window: nil, now: Time.current)
      player = step require_player(player)
      message = step known_message(situation, register, mechanism)
      window_start = step shown_window(window, now)
      window_end = window_start + PersonalMessageChoice::WINDOW

      transaction do
        player.lock!
        next :already_seen if seen_in_window?(player, message, window_start...window_end)

        PersonalMessageView.create!(player_id: player.id, **message.to_h, seen_at: [ now, window_end - 1.second ].min)
        step publish(PersonalMessageSeen.new(data: { player_id: player.id, **message.to_h }), stream_name: stream_name(player.id))
        :recorded
      end
    end

    private

    def known_message(situation, register, mechanism)
      message = PersonalMessageChoice::Mechanism.new(situation.to_s.to_sym, register.to_s.to_sym, mechanism.to_s)
      PersonalTemplates.known?(message.situation, message.register, message.mechanism) ? Success(message) : Failure(:unknown_message)
    end

    def shown_window(window, now)
      current = PersonalMessageChoice.window_start(now)
      return Success(current) if window.nil?

      seconds = Integer(window.to_s, 10, exception: false)
      return Failure(:unknown_window) unless seconds

      start = Time.at(seconds).utc
      valid = PersonalMessageChoice.window_start(start) == start && start <= current && start >= current - MAX_AGE
      valid ? Success(start) : Failure(:unknown_window)
    end

    def seen_in_window?(player, message, span)
      PersonalMessageView.where(player_id: player.id, **message.to_h, seen_at: span).exists?
    end
  end
end
