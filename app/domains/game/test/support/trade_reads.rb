# Trades counted, read and closed straight.
module TradeReads
  def trade_count = Game::Trade.count

  def trade_item_count = Game::TradeItem.count

  def trade_statuses = Game::Trade.order(:id).pluck(:id, :status)

  def change_trade_status(trade_id, status) = Game::Trade.where(id: trade_id).update_all(status:)
end
