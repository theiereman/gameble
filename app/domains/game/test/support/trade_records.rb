# Closed trades written straight, with their cards, for the tests that read a history of trades.
module TradeRecords
  def trade!(proposer, recipient, offered:, requested:, closed_at: 1.day.ago, status: "accepted")
    low, high = [ proposer.id, recipient.id ].minmax
    trade = Game::Trade.create!(low_player_id: low, high_player_id: high, proposer_id: proposer.id, recipient_id: recipient.id, status:,
      proposed_at: closed_at - 1.hour, expires_at: closed_at + 6.days, closed_at:)
    Game::TradeItem.create!(trade_id: trade.id, side: "offer", card_season_id: catalog_card_seasons(:common_card_one).id, quantity: offered)
    Game::TradeItem.create!(trade_id: trade.id, side: "request", card_season_id: catalog_card_seasons(:uncommon_card_one).id, quantity: requested)
    trade
  end

  def one_way_trade!(giver, receiver, closed_at: 1.day.ago) = trade!(giver, receiver, offered: 4, requested: 1, closed_at:)
end
