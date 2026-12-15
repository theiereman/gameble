class DailyPixelSearchesController < ApplicationController
  rate_limit to: 60, within: 1.minute, only: :show, name: "daily-pixel-search",
    by: -> { current_player&.id || request.remote_ip },
    with: -> { head :too_many_requests }

  def show
    authorize :daily_pixel, :search?
    @query = params[:q].to_s.strip
    @frame = Game::DailyPixel::Current.call
    game = @frame && Game::DailyPixel::Progress.call(player: current_player, puzzle_token: @frame.token, locale: I18n.locale)
    @matches = game && !game.finished? ? Catalog::CardSearch.call(query: @query, locale: I18n.locale, excluding_card_ids: game.tried_card_ids) : []
  end
end
