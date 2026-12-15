module OwnMetricsLoading
  extend ActiveSupport::Concern

  private
    def load_own_metrics(owner)
      policy = OwnMetricsPolicy.new(current_player, owner)
      @own_metrics_shown = policy.show?
      @own_metrics = Game::OwnMetrics.for(owner) if @own_metrics_shown
      @public_metrics = Game::PublicMetrics.for(owner, current_player) if policy.public?
    end
end
