# States of players and their sign-ins that no operation sets directly.
module PlayerChanges
  def unsaved_player(**attributes) = Accounts::Player.new(**attributes)

  def change_players(ids, **attributes) = Accounts::Player.where(id: ids).update_all(attributes)

  def force_visibility(player, visibility, **attributes)
    player.update_columns(visibility: Accounts::Player.visibilities[visibility], **attributes)
  end

  def delete_identities(player_ids) = Accounts::Identity.where(player_id: player_ids).delete_all

  def forget_presence(player) = Accounts::Presence.where(player_id: player.id).delete_all
end
