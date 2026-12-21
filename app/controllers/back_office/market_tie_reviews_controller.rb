module BackOffice
  class MarketTieReviewsController < BaseController
    def destroy
      authorize [ :back_office, :market_signals ], :reopen?

      result = Game::Market::ReopenTie.new.call(player: current_player, account_token: params[:account_token], other_token: params[:other_token])
      redirect_to back_office_market_signals_path, status: :see_other, **(result.success? ? {} : { alert: Game::Market::ReopenTie.failure_message(result.failure) })
    end
  end
end
