require_relative "holdings"

# Holdings beyond the plain copies, arranged and read for the tests of the web layer.
module HoldingRows
  include Holdings

  def holding_of(player, card_season_id) = Game::Holding.find_by(player_id: player.id, card_season_id:)
  def holding_count(player = nil) = Game::Holding.where({ player_id: player&.id }.compact).count
  def last_gained_at(player, card_season_id) = Game::Holding.find_by!(player_id: player.id, card_season_id:).last_gained_at
  def held_card_season_ids(player, limit: nil) = Game::Holding.where(player_id: player.id).limit(limit).pluck(:card_season_id)
  def held_quantities(player) = Game::Holding.where(player_id: player.id).order(:card_season_id).pluck(:card_season_id, :quantity)
  def delete_holdings!(player, card_season_id = nil) = Game::Holding.where({ player_id: player.id, card_season_id: }.compact).delete_all
  def update_holdings!(player, card_season_id, **attributes) = Game::Holding.where(player_id: player.id, card_season_id:).update_all(attributes)
  def hold_back_every_copy!(players) = Game::Holding.where(player_id: players.map(&:id)).update_all("reserved = quantity")

  def reserve_one_copy!(players, card_season_id = nil)
    Game::Holding.where({ player_id: players.map(&:id), card_season_id: }.compact).update_all(reserved: 1)
  end

  def unreserve_copies!(player, card_season_id) = update_holdings!(player, card_season_id, reserved: 0)

  # Makes sure the player holds the card-season, one copy if they held none.
  def ensure_held!(player, card_season_id)
    Game::Holding.find_or_create_by!(player_id: player.id, card_season_id:) { it.quantity = 1 }
  end

  # One more copy of the card-season, whatever the player already holds.
  def add_one_copy!(player, card_season_id)
    Game::Holding.find_or_create_by!(player_id: player.id, card_season_id:).increment!(:quantity)
  end
end
