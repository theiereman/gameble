class DuelSeatChannel < Turbo::StreamsChannel
  def subscribed
    name = verified_stream_name_from_params
    if name && own_seat?(name)
      stream_from name
      note_presence
    else
      reject
    end
  end

  periodically(every: Game::DuelClock::HEARTBEAT) { note_presence }

  private

  def note_presence = Game::NoteDuelPresence.new.call(stream_key: @stream_key)

  def own_seat?(name)
    prefix, @stream_key, locale = name.split(":")
    prefix == "duel" && I18n.available_locales.map(&:to_s).include?(locale) && current_player.present? &&
      Game::DuelSeatByKey.call(@stream_key)&.player_id == current_player.id
  end
end
