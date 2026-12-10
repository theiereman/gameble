# Where a player stands in the season allocations.
module Allocations
  def mark_allocation_received(player, season_number)
    Game::PlayerState.where(player_id: player.id).update_all(allocation_received_season: season_number, allocation_seen_season: season_number)
  end
end
