# What the market does about its players' notices, presence and chart.
module MarketNotices
  def market_notice!(**attributes) = Game::Market::Notice.record(**attributes)
  def drop_market_presence! = Game::Market::DropPresenceJob.perform_now
  def forget_chart_publications! = Game::Market::ChartPublication.delete_all
  def noticed_player_ids = Game::Market::Notice.pluck(:player_id)
end
