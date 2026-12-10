# Listings written straight into the table, counted and read.
module MarketListings
  def listing!(seller:, card_season:, settings: Game::Market::CurrentSettings.call, starting_price: 13, current_price: nil,
    hours: 24, ends_at: nil, status: "open", created_at: Time.current)
    Game::Market::Listing.create!(seller_id: seller&.id, card_season_id: card_season.id, settings_id: settings.id, starting_price:,
      current_price: current_price || starting_price, duration_hours: hours, ends_at: ends_at || hours.hours.from_now, status:, created_at:)
  end

  def listing_count = Game::Market::Listing.count
  def latest_listing = Game::Market::Listing.order(:id).last
  def latest_listings(count) = Game::Market::Listing.order(:id).last(count)
  def listing_of(seller) = Game::Market::Listing.find_by!(seller_id: seller.id)
  def listed_card_season_ids(seller) = Game::Market::Listing.where(seller_id: seller.id).pluck(:card_season_id)
  def delete_listings! = Game::Market::Listing.delete_all
  def open_listed_card_season_ids(seller) = Game::Market::Listing.where(seller_id: seller.id, status: "open").pluck(:card_season_id)
end
