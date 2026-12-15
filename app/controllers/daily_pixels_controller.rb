class DailyPixelsController < ApplicationController
  def show
    authorize :daily_pixel, :show?

    @frame = Game::DailyPixel::Current.call
    @game = Game::DailyPixel::Progress.call(player: current_player, puzzle_token: @frame.token, locale: I18n.locale) if @frame
  end
end
