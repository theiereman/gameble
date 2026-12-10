module MarketSales
  def sold!(card_season, price, sold_at: Time.current, seller: accounts_players(:player), buyer: nil, average_after_sale: nil,
    settings: Game::Market::CurrentSettings.call)
    Game::Market::Listing.create!(seller_id: seller&.id, leader_id: buyer&.id, leader_maximum: (price if buyer), card_season_id: card_season.id, settings_id: settings.id,
      starting_price: [ price, 13 ].min, current_price: price, duration_hours: 24, ends_at: sold_at, status: "sold", sold_at:, final_price: price, average_after_sale:)
  end

  # A buy order served by a direct sale, straight into the table.
  def served!(card_season, price, served_at: Time.current, seller: accounts_players(:player), buyer: accounts_players(:moderator), average_after_sale: price,
    settings: Game::Market::CurrentSettings.call)
    Game::Market::Order.create!(player_id: buyer.id, card_id: card_season.card_id, settings:, price:, expires_at: served_at + 7.days, status: "served",
      seller_id: seller&.id, served_card_season_id: card_season.id, served_at:, average_after_sale:)
  end

  # A direct sale of the past replayed on an open order: the order marked served and its event published under the seller's bank lock.
  def serve!(order, card_season, seller: accounts_players(:player), served_at: Time.current)
    mark_served!(order, card_season, seller:, served_at:)
    publish_sale!(Game::Market::OrderServed.about(order), seller)
    order
  end

  # The wanted table's past direct sales replayed: each order marked served, then the one event that carried them.
  def serve_from_table!(sales, seller: accounts_players(:player))
    rows = sales.map do |card_season, order|
      mark_served!(order, card_season, seller:)
      { order_id: order.id, buyer_id: order.player_id, card_season_id: card_season.id, price: order.price }
    end
    publish_sale!(Game::Market::WantedChoicesApplied.with(seller_id: seller&.id, listing_ids: [], entrusted: [], sales: rows), seller)
  end

  def mark_served!(order, card_season, seller:, served_at: Time.current)
    order.update!(status: "served", seller_id: seller&.id, served_card_season_id: card_season.id, served_at:, average_after_sale: order.price)
  end

  def publish_sale!(event, seller)
    ApplicationRecord.transaction do
      Game::BankLock.acquire(seller.id)
      Rails.configuration.event_store.publish(event, stream_name: Game::Operation.stream_name(seller.id))
    end
  end
end
