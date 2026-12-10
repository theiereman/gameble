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

  def mint!(player, amount)
    Game::Market::Ledger.post(Game::Market::Mint.credit(player_id: player.id, amount:, settings_id: Game::Market::CurrentSettings.call.id))
  end
end
