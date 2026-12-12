require_relative "../../app/domains/game/test/support/game_metrics"
require_relative "market_core_handlers"
require_relative "singleton_stub"

module CapturedMetrics
  include GameMetrics
  include MarketCoreHandlers
  include SingletonStub

  def publish(event)
    market_core_events(:metrics).include?(event.class) ? handle_market_event(:metrics, event) : handle_game_metrics(event)
  end

  def capture_metrics
    @seen = []
    stub_singleton(Sentry::Metrics, :count, ->(name, attributes: nil, **) { @seen << [ :count, name, attributes ] }) do
      stub_singleton(Sentry::Metrics, :distribution, ->(name, value, **) { @seen << [ :distribution, name, value ] }) { yield }
    end
    @seen
  end
end
