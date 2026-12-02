module OwnMetricsLoading
  extend ActiveSupport::Concern

  private
    def load_own_metrics(owner)
      @own_metrics_shown = OwnMetricsPolicy.new(current_player, owner).show?
      @own_metrics = Game::OwnMetrics.for(owner) if @own_metrics_shown
    end
end
