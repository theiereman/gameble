# What players hold: copies of card-seasons, given, changed and read straight
# in the holdings, the arrangement of the tests that read or trade them.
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
  def holding_of(player, card_season_id) = Game::Holding.find_by(player_id: player.id, card_season_id:)
  def holding_count(player = nil) = Game::Holding.where({ player_id: player&.id }.compact).count
  def last_gained_at(player, card_season_id) = Game::Holding.find_by!(player_id: player.id, card_season_id:).last_gained_at
  def held_card_season_ids(player, limit: nil) = Game::Holding.where(player_id: player.id).limit(limit).pluck(:card_season_id)
  def held_quantities(player) = Game::Holding.where(player_id: player.id).order(:card_season_id).pluck(:card_season_id, :quantity)
  def delete_holdings!(player, card_season_id = nil) = Game::Holding.where({ player_id: player.id, card_season_id: }.compact).delete_all
  def hold_back_every_copy!(players) = Game::Holding.where(player_id: players.map(&:id)).update_all("reserved = quantity")

  def reserve_one_copy!(players, card_season_id = nil)
    Game::Holding.where({ player_id: players.map(&:id), card_season_id: }.compact).update_all(reserved: 1)
  end

  # Makes sure the player holds the card-season, one copy if they held none.
  def ensure_held!(player, card_season_id)
    Game::Holding.find_or_create_by!(player_id: player.id, card_season_id:) { it.quantity = 1 }
  end

  # One more copy of the card-season, whatever the player already holds.
  def add_one_copy!(player, card_season_id)
    Game::Holding.find_or_create_by!(player_id: player.id, card_season_id:).increment!(:quantity)
  end

  def forget_holdings(player) = Game::Holding.where(player_id: player.id).delete_all
  def holding_rows = Game::Holding.order(:id).pluck(:id, :quantity)

  def set_reserved_copies(player, card_season_id, reserved)
    Game::Holding.where(player_id: player.id, card_season_id:).update_all(reserved:)
  end

  def add_reserved_copy(player, card_season_id)
    holding = Game::Holding.find_or_initialize_by(player_id: player.id, card_season_id:)
    holding.update!(quantity: holding.quantity.to_i + 1, reserved: holding.reserved.to_i + 1)
  end

  def held_card_season_id(player) = Game::Holding.where(player_id: player.id).pick(:card_season_id)

  def unreserve_copies!(player, card_season_id) = set_reserved_copies(player, card_season_id, 0)

  def set_last_gained_at(player, card_season_ids, at)
    Game::Holding.where(player_id: player.id, card_season_id: card_season_ids).update_all(last_gained_at: at)
  end
end
