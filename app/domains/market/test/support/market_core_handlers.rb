# The market's handlers of the core's events, by section of its subscriptions.
module MarketCoreHandlers
  def handle_market_event(section, event) = market_core_handler(section).call(event)

  def market_core_handler_name(section) = market_core_handler(section).to_s

  def market_core_events(section) = Game::Market::Handlers::CoreSubscriptions::SECTIONS.fetch(section).values.first

  private

  def market_core_handler(section) = Game::Market::Handlers::CoreSubscriptions::SECTIONS.fetch(section).keys.first
end
