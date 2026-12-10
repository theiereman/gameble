# Custom sets and the Steam library set, read and removed straight.
module CustomSetReads
  def library_set_count(player) = Game::CustomSet.steam_library.where(player_id: player.id).count
  def any_library_set? = Game::CustomSet.steam_library.exists?
  def library_set?(player) = Game::CustomSet.steam_library.exists?(player_id: player.id)
  def library_set_of(player) = Game::CustomSet.steam_library.find_by!(player_id: player.id)
  def custom_set_count = Game::CustomSet.count
  def custom_set?(id) = Game::CustomSet.exists?(id)
  def custom_set_of?(player) = Game::CustomSet.exists?(player_id: player.id)
  def delete_custom_set!(id) = Game::CustomSet.where(id:).delete_all
  def custom_set_card_ids(custom_set_id) = Game::CustomSetGame.where(custom_set_id:).order(:card_id).pluck(:card_id)
  def custom_set_game_count(custom_set_id) = Game::CustomSetGame.where(custom_set_id:).count
end
