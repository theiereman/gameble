# Players and their sign-ins, written, changed and read behind the operations.
module PlayerRecords
  def create_player(**attributes) = Accounts::Player.create!(**attributes)

  # A player with a Steam id of their own, told apart by `number`.
  def stranger(number) = create_player(steam_id: "7656119796031#{number.to_s.rjust(4, "0")}")
  def delete_players(ids) = Accounts::Player.where(id: ids).delete_all
  def fresh_player(id) = Accounts::Player.find(id)
  def new_stream_key = Accounts::Player.new_stream_key
  def visibility_value(name) = Accounts::Player.visibilities.fetch(name)
  def create_identity!(player, **attributes) = Accounts::Identity.create!(player:, **attributes)
  def delete_clerk_user_queue = Accounts::DeleteClerkUserJob.new.queue_name
  def email_hash_of(address) = Accounts::EmailHash.call(address)
  def identity_count = Accounts::Identity.count

  def unsaved_player(**attributes) = Accounts::Player.new(**attributes)

  def delete_identities(player_ids) = Accounts::Identity.where(player_id: player_ids).delete_all

  def force_visibility(player, visibility, banned_at: nil)
    player.update_columns({ visibility: Accounts::Player.visibilities[visibility], banned_at: }.compact)
  end

  def ban_straight!(player_ids) = Accounts::Player.where(id: player_ids).update_all(banned_at: Time.current)
  def make_public!(player_ids) = Accounts::Player.where(id: player_ids).update_all(visibility: "public")
  def erase_straight!(player_ids) = Accounts::Player.where(id: player_ids).update_all(deleted_at: Time.current, steam_id: nil)

  def turn_reduced_motion_off!(player) = Accounts::Player.find(player.id).update!(reduced_motion: false)
  def backdate_every_player!(created_at) = Accounts::Player.update_all(created_at:)
  def forget_every_last_seen! = Accounts::Player.update_all(last_seen_at: nil)
end
