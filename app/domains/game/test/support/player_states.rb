# The game's state row of a player.
module PlayerStates
  def player_state_values(player, *columns) = Game::PlayerState.where(player_id: player.id).pick(*columns)
  def player_state_snapshot(player) = Game::PlayerState.find_by!(player_id: player.id).attributes
  def player_state_count(player = nil) = Game::PlayerState.where({ player_id: player&.id }.compact).count
  def collection_watermarks = Game::PlayerState.pluck(:collection_seen_up_to)
  def delete_player_state!(player) = Game::PlayerState.where(player_id: player.id).delete_all
  def contribution_marked?(player) = Game::PlayerState.where(player_id: player.id).where.not(code_contribution_at: nil).exists?
  def supporter_marked?(player) = Game::PlayerState.where(player_id: player.id).where.not(supporter_at: nil).exists?

  def mark_allocation_received(player, season_number)
    Game::PlayerState.where(player_id: player.id).update_all(allocation_received_season: season_number, allocation_seen_season: season_number)
  end

  def mark_collection_seen!(player, at) = Game::PlayerState.where(player_id: player.id).update_all(collection_seen_up_to: at)

  def mark_allocation_seen!(player, season_number)
    Game::PlayerState.where(player_id: player.id).update_all(allocation_seen_season: season_number)
  end

  def wear_card_back!(player, back) = Game::PlayerState.where(player_id: player.id).update_all(active_card_back: back)

  def forget_card_back_season!(player) = Game::PlayerState.where(player_id: player.id).update_all(active_card_back_season: nil)
end
