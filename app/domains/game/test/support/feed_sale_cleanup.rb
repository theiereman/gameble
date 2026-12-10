# The feed entries of market sales point at orders, so they go before the orders do.
module FeedSaleCleanup
  def forget_sale_entries = Game::FeedEntry.where.not(order_id: nil).delete_all
end
