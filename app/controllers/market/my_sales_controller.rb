module Market
  class MySalesController < ApplicationController
    include Market::DeskLoading
    include Market::RowPages

    def show
      authorize %i[market my_sale], :show?
      @groups = Game::Market::SellerListings.call(player: current_player, locale: I18n.locale)
      @sections = row_sections({ "in-progress" => @groups.in_progress, "ended" => @groups.ended }, path: market_my_sales_path)
      @suspended = Game::Market::MarketState.call.suspended?
      return render(formats: :turbo_stream) if next_rows?

      load_desk
      @sale_limit = Game::Capacity.limit(current_player, :sale)
      @landing = params[:landing].to_s if params.key?(:landing)
      render formats: :html
    end
  end
end
