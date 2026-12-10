module BackOffice
  class DuelsController < BaseController
    def show
      authorize [ :back_office, :duels ], :show?
      @versions = Game::DuelBalance.versions
      version = Integer(params[:version], exception: false)
      @version = @versions.include?(version) ? version : @versions.first
      @report = Game::DuelBalance.call(@version)
      @shapes = Game::DuelDeckShapes.call(@version) if @report.kind == :lanes
      @styles = Game::DuelDeckStyles.call(@shapes, @version) if @shapes.present?
    end
  end
end
