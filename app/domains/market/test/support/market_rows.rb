require_relative "market_records"
require_relative "market_notices"
require_relative "market_prices"

# Market rows the tests of the web layer arrange beyond the market's own.
module MarketRows
  include MarketRecords
  include MarketNotices
  include MarketPrices

  def average_price_of!(card_season_id, average:, sales_used:)
    Game::Market::EditionPrice.create!(card_season_id:, average:, sales_used:)
  end

  # Folds sales of these prices into the average the edition already has.
  def fold_into_average_price!(card_season_id, prices)
    row = Game::Market::EditionPrice.find_or_initialize_by(card_season_id:)
    row.update!(average: prices.sum / prices.size, sales_used: prices.size + row.sales_used, refreshed_at: Time.current)
  end

  def average_price_count = Game::Market::EditionPrice.count
  def insert_wanted!(rows) = Game::Market::Wanted.insert_all(rows)

  def mint!(player, amount, settings: Game::Market::CurrentSettings.call)
    Game::Market::Ledger.post(Game::Market::Mint.credit(player_id: player.id, amount:, settings_id: settings.id))
  end

  def unfunded_order!(player, card_season, price:, settings: Game::Market::CurrentSettings.call, expires_at: 7.days.from_now)
    Game::Market::Order.create!(player_id: player.id, card_id: card_season.card_id, settings:, price:, expires_at:)
  end

  def sole_order = Game::Market::Order.sole
  def open_listed_card_season_ids(seller) = Game::Market::Listing.where(seller_id: seller.id, status: "open").pluck(:card_season_id)
end
