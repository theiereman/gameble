# Average sale prices written straight.
module MarketPrices
  def average_price!(card_season, average:, sales_used: 5)
    Game::Market::EditionPrice.create!(card_season_id: card_season.id, average:, sales_used:)
  end

  def forget_average_prices! = Game::Market::EditionPrice.delete_all
end
