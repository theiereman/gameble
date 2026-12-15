class DailyPixelImagesController < ApplicationController
  CONTENT_TYPE = "image/png".freeze

  def show
    authorize :daily_pixel, :show?
    image = Game::DailyPixel::StepImage.call(puzzle_token: params[:puzzle_token], step_token: params[:token])
    return not_found if image.nil?

    expires_in [ (image.next_change - Time.current).floor, 0 ].max.seconds
    response.headers["X-Robots-Tag"] = "noindex"
    send_data image.png, type: CONTENT_TYPE, disposition: :inline
  end

  private
    def not_found
      response.headers["Cache-Control"] = "no-store"
      head :not_found
    end
end
