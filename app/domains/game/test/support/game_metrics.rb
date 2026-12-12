# Hands an event to the game's metrics handler.
module GameMetrics
  def handle_game_metrics(event) = Game::Handlers::Metrics.call(event)
end
