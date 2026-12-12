# The presences and push devices players hold.
module PresenceRecords
  def presence_count(player = nil) = player ? Accounts::Presence.where(player_id: player.id).count : Accounts::Presence.count
  def presence_expiry(player) = Accounts::Presence.find_by!(player_id: player.id).expires_at
  def sole_presence_expiry = Accounts::Presence.sole.expires_at
  def presence_tokens = Accounts::Presence.pluck(:token)
  def unsaved_push_device(platform) = Accounts::PushDevice.new(platform:)
  def sole_push_device = Accounts::PushDevice.sole
  def forget_presence(player) = Accounts::Presence.where(player_id: player.id).delete_all
  def push_device_count = Accounts::PushDevice.count
end
