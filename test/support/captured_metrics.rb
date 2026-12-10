module CapturedMetrics
  def publish(event)
    handler = market_core_events(:metrics).include?(event.class) ? market_core_handler(:metrics) : Game::Handlers::Metrics
    handler.call(event)
  end

  def capture_metrics
    @seen = []
    stub_singleton(Sentry::Metrics, :count, ->(name, attributes: nil, **) { @seen << [ :count, name, attributes ] }) do
      stub_singleton(Sentry::Metrics, :distribution, ->(name, value, **) { @seen << [ :distribution, name, value ] }) { yield }
    end
    @seen
  end
end
