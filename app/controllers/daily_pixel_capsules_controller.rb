class DailyPixelCapsulesController < ApplicationController
  throttle_player to: 5, only: :create, path: -> { daily_pixel_path }, alert: "daily_pixel_capsules.create.throttled"

  def create
    authorize :daily_pixel, :collect?

    result = Game::DailyPixel::CollectCapsule.new.call(player: current_player)
    tone = result.success? ? :notice : :alert
    message = result.success? ? t("daily_pixel_capsules.create.collected") : Game::DailyPixel::CollectCapsule.failure_message(result.failure)

    respond_to do |format|
      format.turbo_stream do
        @bank = Game::BankSummary.call(current_player)
        @frame = Game::DailyPixel::Current.call
        @game = @frame && Game::DailyPixel::Progress.call(player: current_player, puzzle_token: @frame.token, locale: I18n.locale)
        @message = message
        @tone = tone
      end
      format.html { redirect_back_or_to daily_pixel_path, tone => message, status: :see_other }
    end
  end
end
