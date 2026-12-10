# First discoveries written and forgotten straight.
module DiscoveryRecords
  def discoveries!(player, card_season_ids, at: Time.current)
    Game::FirstDiscovery.insert_all!(Array(card_season_ids).map do |card_season_id|
      { card_season_id:, player_id: player.id, discovered_at: at, created_at: at, updated_at: at }
    end)
  end

  def forget_discoveries!(card_season_id = nil)
    Game::FirstDiscovery.where({ card_season_id: }.compact).delete_all
  end

  # [ player_id, pack_id ] of each discovery of the card-season.
  def discoveries_of(card_season_id) = Game::FirstDiscovery.where(card_season_id:).pluck(:player_id, :pack_id)
end
