# Holdings changed or listed straight.
module HoldingChanges
  def forget_holdings(player) = Game::Holding.where(player_id: player.id).delete_all

  def holding_rows = Game::Holding.order(:id).pluck(:id, :quantity)

  def set_reserved_copies(player, card_season_id, reserved)
    Game::Holding.where(player_id: player.id, card_season_id:).update_all(reserved:)
  end

  def add_reserved_copy(player, card_season_id)
    holding = Game::Holding.find_or_initialize_by(player_id: player.id, card_season_id:)
    holding.update!(quantity: holding.quantity.to_i + 1, reserved: holding.reserved.to_i + 1)
  end
end
