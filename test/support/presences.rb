module Presences
  def self.open(*players, expires_at: 1.day.from_now)
    players.each { Accounts::Presence.create!(player: it, token: SecureRandom.hex(8), expires_at:) }
  end

  def self.close(*players) = Accounts::Presence.where(player_id: players.map(&:id)).delete_all
end
