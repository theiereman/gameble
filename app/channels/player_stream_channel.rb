class PlayerStreamChannel < Turbo::StreamsChannel
  RENEWAL = 2.minutes

  periodically :renew_presence, every: RENEWAL

  def subscribed
    name = verified_stream_name_from_params
    if name && own_stream?(name)
      stream_from name
      open_presence
    else
      reject
    end
  end

  def unsubscribed
    Accounts::ClosePresence.new.call(token: @presence_token) if @presence_token
  end

  private

  def own_stream?(name)
    current_player.present? && PlayerStream.names(current_player).include?(name)
  end

  def open_presence
    @presence_token = SecureRandom.urlsafe_base64(16)
    Accounts::OpenPresence.new.call(player_id: current_player.id, token: @presence_token).value!
  end

  def renew_presence
    Accounts::RenewPresence.new.call(token: @presence_token) if @presence_token
  end
end
