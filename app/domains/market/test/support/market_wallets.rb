# PiCoins given to and read from a player's wallet.
module MarketWallets
  def wallet(player) = Game::Market::Wallet.find_by!(player_id: player.id)

  def figures(player) = wallet(player).attributes.values_at("available", "committed")

  def set_available(player, amount) = Game::Market::Wallet.where(player_id: player.id).update_all(available: amount)

  # Minted PiCoins, `committed` of them already held.
  def give_picoins(player, available:, committed: 0, settings: Game::Market::CurrentSettings.call)
    post_entry(player, :mint, available_delta: available + committed, committed_delta: 0, settings:)
    post_entry(player, :hold, available_delta: -committed, committed_delta: committed, settings:)
  end

  def commission_on(price, settings) = Game::Market::AuctionMath.commission(price, settings.commission_basis_points)

  def minimum_bid_on(price:, starting_price:, settings:)
    Game::Market::AuctionMath.minimum_bid(price:, starting_price:, basis_points: settings.increment_basis_points)
  end

  private

  def post_entry(player, kind, available_delta:, committed_delta:, settings:)
    Game::Market::Ledger.post([ Game::Market::Ledger::Entry.new(player_id: player.id, kind:, available_delta:, committed_delta:, settings_id: settings.id) ])
  end
end
