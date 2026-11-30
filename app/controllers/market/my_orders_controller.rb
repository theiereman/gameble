module Market
  class MyOrdersController < ApplicationController
    include Market::DeskLoading
    include Market::RowPages

    def show
      authorize %i[market my_order], :show?
      @orders = Game::Market::PlayerOrders.call(player: current_player, locale: I18n.locale)
      @sections = row_sections({ "in-progress" => @orders.in_progress, "recent" => @orders.recent }, path: market_my_orders_path)
      return render(formats: :turbo_stream) if next_rows?

      @placed = @orders.in_progress.find { it.token == flash[:placed_order].to_s }
      @balance = Game::Market::Balance.call(current_player) if @placed
      @suspended = Game::Market::MarketState.call.suspended?
      load_desk
      render formats: :html
    end
  end
end
