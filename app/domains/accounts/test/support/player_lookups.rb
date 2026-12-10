require_relative "player_records"

# Players read and changed behind the operations, for tests that need a record of their own to pass on.
module PlayerLookups
  include PlayerRecords

  def fresh_player(id) = Accounts::Player.find(id)
  def unsaved_player(**attributes) = Accounts::Player.new(**attributes)
  def new_stream_key = Accounts::Player.new_stream_key
  def visibility_value(name) = Accounts::Player.visibilities.fetch(name)
  def create_identity!(player, **attributes) = Accounts::Identity.create!(player:, **attributes)
  def delete_clerk_user_queue = Accounts::DeleteClerkUserJob.new.queue_name
end
