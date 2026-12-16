class TradeMessagesController < ApplicationController
  RATE_LIMIT = 10
  RATE_WINDOW = 30.seconds

  rate_limit to: RATE_LIMIT, within: RATE_WINDOW, only: :create, by: -> { current_player&.id || request.remote_ip }, with: :throttled

  def create
    authorize :trade_message, :create?
    trade = Game::TradesOf.find(current_player, params[:token]) || raise(ActiveRecord::RecordNotFound)

    result = Game::Conversations::PostMessage.new.call(player: current_player, trade_token: trade.token, body: params[:body])
    if result.success?
      sent(trade, result.value!)
    elsif result.failure == :trade_not_found
      raise ActiveRecord::RecordNotFound
    else
      refused(trade, Game::Conversations::PostMessage.failure_message(result.failure), status: :unprocessable_content)
    end
  end

  private
    def sent(trade, message)
      line, trade_token, count = Game::Conversations::TradeThread.message(message.token, current_player)
      respond_to do |format|
        format.turbo_stream { render locals: { line:, trade_token:, count: } }
        format.html { redirect_to trade_path(token: trade.token), status: :see_other }
      end
    end

    def refused(trade, reason, status:)
      respond_to do |format|
        format.turbo_stream { render :refused, locals: { trade:, body: params[:body].to_s, reason: }, status: }
        format.html { redirect_to trade_path(token: trade.token), alert: reason, status: :see_other }
      end
    end

    def throttled
      trade = Game::TradesOf.find(current_player, params[:token]) || raise(ActiveRecord::RecordNotFound)
      refused(trade, t("trades.thread.throttled", seconds: RATE_WINDOW.to_i), status: :too_many_requests)
    end
end
