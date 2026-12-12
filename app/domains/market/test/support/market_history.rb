require_relative "market_sales"

# Past sales and bids written straight, for the tests that read a history of the market.
module MarketHistory
  include MarketSales

  def sale!(seller, buyer, card_season, price, sold_at: 1.day.ago, average_after_sale: nil, settings: Game::Market::CurrentSettings.call)
    sold!(card_season, price, sold_at:, seller:, buyer:, average_after_sale:, settings:)
  end

  # Enough past sales of the edition, at `average`, for it to have an average price.
  def priced_history!(card_season, average:, sales: Game::Market::EditionPrice::MINIMUM_SALES)
    sales.times { |ago| sale!(accounts_players(:administrator), accounts_players(:banned), card_season, average, sold_at: (60 + ago).days.ago, average_after_sale: average) }
  end

  def bid!(bidder, listing, outcome: "leading", created_at: 1.day.ago)
    bid_record!(bidder, listing, outcome:, maximum: listing.current_price + 1, price_after: listing.current_price, created_at:)
  end

  def bid_record!(bidder, listing, maximum:, price_after:, outcome:, **attributes)
    Game::Market::Bid.create!(listing:, player_id: bidder.id, maximum:, price_after:, outcome:, **attributes)
  end
end
