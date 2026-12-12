# First discoveries, written, read and forgotten straight.
module Discoveries
  def discoveries!(player, card_season_ids, at: Time.current)
    Game::FirstDiscovery.insert_all!(Array(card_season_ids).map do |card_season_id|
      { card_season_id:, player_id: player.id, discovered_at: at, created_at: at, updated_at: at }
    end)
  end

  # [ player_id, pack_id ] of each discovery of the card-season.
  def discoveries_of(card_season_id) = Game::FirstDiscovery.where(card_season_id:).pluck(:player_id, :pack_id)
  def discover!(player, card_season_id, at) = Game::FirstDiscovery.create!(card_season_id:, player_id: player.id, discovered_at: at)
  def insert_discoveries!(rows) = Game::FirstDiscovery.insert_all!(rows)

  def forget_discoveries!(card_season_ids = nil) = Game::FirstDiscovery.where({ card_season_id: card_season_ids }.compact).delete_all

  def reassign_discovery!(card_season_id, player, at:)
    Game::FirstDiscovery.where(card_season_id:).update_all(player_id: player.id, discovered_at: at)
  end
end
