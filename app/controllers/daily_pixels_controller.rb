class DailyPixelsController < ApplicationController
  def show
    authorize :daily_pixel, :show?

    @now = Time.current
    @frame = Game::DailyPixel::Current.call(now: @now)
    @game = Game::DailyPixel::Progress.call(player: current_player, puzzle_token: @frame.token, locale: I18n.locale) if @frame
    @numbers = Game::DailyPixel::DayNumbers.call(puzzle_token: @frame.token, player: current_player, now: @now) if @game&.finished?
  end
end
