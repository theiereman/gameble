class DailyPixelAnswersController < ApplicationController
  throttle_player to: 30, only: :create, path: -> { daily_pixel_path }, alert: "daily_pixel_answers.create.throttled"

  def create
    authorize :daily_pixel, :answer?

    result = Game::DailyPixel::Answer.new.call(player: current_player, puzzle_token: params[:puzzle].to_s, slug: params[:slug].to_s, season_number: params[:season].to_s)
    flash[:alert] = Game::DailyPixel::Answer.failure_message(result.failure) if result.failure?
    flash[:unveil] = true if result.success?
    redirect_to daily_pixel_path, status: :see_other
  end
end
