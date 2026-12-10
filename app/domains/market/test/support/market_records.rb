require "support/singleton_stub"

# What the market's tables hold, counted and read for assertions.
module MarketRecords
  include SingletonStub

  def listing_count = Game::Market::Listing.count
  def bid_count = Game::Market::Bid.count
  def order_count = Game::Market::Order.count
  def wallet_count = Game::Market::Wallet.count
  def market_settings_count = Game::Market::Settings.count
  def daily_snapshot_count = Game::Market::DailySnapshot.count
  def ledger_entry_count(**where) = Game::Market::LedgerEntry.where(where).count

  def latest_order = Game::Market::Order.last
  def latest_listing = Game::Market::Listing.order(:id).last
  def latest_listings(count) = Game::Market::Listing.order(:id).last(count)
  def listing_of(seller) = Game::Market::Listing.find_by!(seller_id: seller.id)
  def listed_card_season_ids(seller) = Game::Market::Listing.where(seller_id: seller.id).pluck(:card_season_id)
  def open_order = Game::Market::Order.find_by!(status: "open")

  def delete_market_settings! = Game::Market::Settings.delete_all
  def delete_listings! = Game::Market::Listing.delete_all
  def mark_market_never_opened! = Game::Market::Settings.update_all(first_opened_at: nil)
  def starting_setting(name) = Game::Market::StartingSettings::ATTRIBUTES.fetch(name)

  def skip_order_ids_to(value)
    Game::Market::Order.connection.execute("SELECT setval(pg_get_serial_sequence('game_market_orders', 'id'), #{Integer(value)})")
  end

  def with_ledger_deadlock(&) = stub_singleton(Game::Market::Ledger, :post, ->(_entries) { raise ActiveRecord::Deadlocked }, &)

  def with_open_order_conflict(&) = stub_singleton(Game::Market::Order, :create!, proc { raise ActiveRecord::RecordNotUnique }, &)
end
