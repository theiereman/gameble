# Average sale prices written and read straight.
module MarketPrices
  def average_price!(card_season, average:, sales_used: 5)
    Game::Market::EditionPrice.create!(card_season_id: card_season.id, average:, sales_used:)
  end

  def forget_average_prices! = Game::Market::EditionPrice.delete_all

  def average_price_of!(card_season_id, average:, sales_used:)
    Game::Market::EditionPrice.create!(card_season_id:, average:, sales_used:)
  end

  # Folds sales of these prices into the average the edition already has.
  def fold_into_average_price!(card_season_id, prices)
    row = Game::Market::EditionPrice.find_or_initialize_by(card_season_id:)
    row.update!(average: prices.sum / prices.size, sales_used: prices.size + row.sales_used, refreshed_at: Time.current)
  end

  def average_price_count = Game::Market::EditionPrice.count
end
