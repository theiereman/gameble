module BackOffice
  class MissionsController < BaseController
    def show
      authorize [ :back_office, :missions ], :show?
      @figures = Game::Missions::CompletionFigures.call
    end
  end
end
