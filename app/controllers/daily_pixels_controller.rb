class DailyPixelsController < ApplicationController
  def show
    authorize :daily_pixel, :show?

    @frame = Game::DailyPixel::Current.call
  end
end
