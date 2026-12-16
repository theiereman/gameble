class TradeMessageReadsController < ApplicationController
  RATE_LIMIT_WINDOW = 1.minute

  rate_limit to: 60, within: RATE_LIMIT_WINDOW, only: :create,
    by: -> { current_player&.id || request.remote_ip }, with: :throttled

  def create
    authorize :trade_message_read, :create?
    trade = Game::TradesOf.find(current_player, params[:token]) || raise(ActiveRecord::RecordNotFound)

    result = Game::Conversations::MarkConversationRead.new.call(player: current_player, trade_token: trade.token)
    head(result.success? ? :no_content : :unprocessable_content)
  end

  private
    def throttled
      response.headers["Retry-After"] = RATE_LIMIT_WINDOW.to_i.to_s
      head :too_many_requests
    end
end
