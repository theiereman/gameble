module BackOffice
  class DailyPixelsController < BaseController
    def show
      authorize [ :back_office, :daily_pixel ], :show?
      @days = Game::DailyPixel::RecentDays.call
    end
  end
end
