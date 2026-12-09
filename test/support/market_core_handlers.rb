module MarketCoreHandlers
  def market_core_handler(section) = Game::Market::Handlers::CoreSubscriptions::SECTIONS.fetch(section).keys.first

  def market_core_events(section) = Game::Market::Handlers::CoreSubscriptions::SECTIONS.fetch(section).values.first
end
