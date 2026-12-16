require_relative "market_settings"

# PiCoins minted to a player and fees they pay the Brotherhood, written through the ledger at a given time.
module MarketFees
  include MarketSettings

  def mint_picoins(players, amount, at:)
    @fee_settings = open_market!
    travel_to(at) { players.each { Game::Market::Ledger.post(Game::Market::Mint.credit(player_id: it.id, amount:, settings_id: @fee_settings.id)) } }
  end

  def pay_fee(player, kind, amount, at:)
    travel_to(at) { Game::Market::Ledger.post(Game::Market::Ledger::Entry.new(player_id: player.id, kind:, available_delta: -amount, settings_id: @fee_settings.id)) }
  end
end
