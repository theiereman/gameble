require_relative "../../../accounts/test/support/player_records"

# Removes what a market race committed for real; the including module gives purge_player_rows and purge_events.
module MarketRaces
  include PlayerRecords

  # Removes a committed market race's listing, its settings and every row of its players.
  def purge_market_race(players, listing:, settings:, card: nil)
    listing_ids = Array(listing).map(&:id)
    Game::Market::Bid.where(listing_id: listing_ids).delete_all
    Game::Market::LedgerEntry.where(player_id: players).delete_all
    Game::Market::Wallet.where(player_id: players).delete_all
    Game::Market::Notice.where(listing_id: listing_ids).delete_all
    Game::Market::Order.where(listing_id: listing_ids).update_all(listing_id: nil)
    Game::Market::Listing.where(id: listing_ids).delete_all
    Game::Market::EditionPrice.where(card_season_id: card.id).delete_all if card
    purge_player_rows(players)
    purge_events(players)
    Game::Market::Settings.where(id: settings.id).delete_all
    delete_players(players)
  end
end
