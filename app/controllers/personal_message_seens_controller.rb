class PersonalMessageSeensController < ApplicationController
  RATE_LIMIT_WINDOW = 1.minute

  rate_limit to: 60, within: RATE_LIMIT_WINDOW, only: :create,
    by: -> { current_player&.id || request.remote_ip }, with: :throttled

  def create
    authorize :personal_message_seen, :create?

    result = Game::RecordPersonalMessageSeen.new.call(player: current_player, situation: params[:situation], register: params[:register], mechanism: params[:mechanism], window: params[:window])
    head(result.success? ? :no_content : :unprocessable_content)
  end

  private
    def throttled
      response.headers["Retry-After"] = RATE_LIMIT_WINDOW.to_i.to_s
      head :too_many_requests
    end
end
