# Gives a player copies of a card-season, straight into the holdings: the
# arrangement of the tests that read or trade what a player holds.
module Holdings
  # `gained_at`: when the copies were last gained (nil: before the tracking of
  # new cards, never new).
  def hold(player, card_season_id, quantity = 1, reserved: 0, gained_at: nil)
    Game::Holding.create!(player_id: player.id, card_season_id:, quantity:, reserved:, last_gained_at: gained_at)
  end

  # Copies of each card-season of `ids`, last gained at `gained_at`.
  def hold_all(player, ids, gained_at: nil, quantity: 1)
    now = Time.current
    Game::Holding.insert_all!(ids.map { |card_season_id| { player_id: player.id, card_season_id:, quantity:, last_gained_at: gained_at, created_at: now, updated_at: now } })
  end

  # Adds copies to what the player already holds of the card-season.
  def give_copies(player, card_season_id, quantity)
    holding = Game::Holding.find_or_initialize_by(player_id: player.id, card_season_id:)
    holding.update!(quantity: holding.quantity.to_i + quantity)
  end

  # How many copies the player holds of the card-season, 0 without a holding.
  def copies_of(player, card_season_id) = Game::Holding.where(player_id: player.id, card_season_id:).sum(:quantity)

  def reserved_copies_of(player, card_season_id) = Game::Holding.find_by!(player_id: player.id, card_season_id:).reserved

  # Every copy of the player's holdings, or of one card-season, held back.
  def reserve_all_copies(player, card_season_id = nil)
    Game::Holding.where({ player_id: player.id, card_season_id: }.compact).update_all("reserved = quantity")
  end

  def set_copies(player, card_season_id, quantity) = Game::Holding.where(player_id: player.id, card_season_id:).update_all(quantity:)

  def reserved_copies_of(player, card_season_id) = Game::Holding.find_by!(player_id: player.id, card_season_id:).reserved

  # Every copy of the player's holdings, or of one card-season, held back.
  def reserve_all_copies(player, card_season_id = nil)
    Game::Holding.where({ player_id: player.id, card_season_id: }.compact).update_all("reserved = quantity")
  end

  def set_copies(player, card_season_id, quantity) = Game::Holding.where(player_id: player.id, card_season_id:).update_all(quantity:)
end
