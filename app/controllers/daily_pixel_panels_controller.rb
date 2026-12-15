class DailyPixelPanelsController < ApplicationController
  def show
    authorize :daily_pixel, :panel?

    @frame = Game::DailyPixel::Current.call
    @game = @frame && Game::DailyPixel::Progress.call(player: current_player, puzzle_token: @frame.token, locale: I18n.locale)
  end
end
