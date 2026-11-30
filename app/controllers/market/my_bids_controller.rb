module Market
  class MyBidsController < ApplicationController
    include Market::DeskLoading
    include Market::RowPages

    def show
      authorize %i[market my_bid], :show?
      @groups = Game::Market::BidderListings.call(player: current_player, locale: I18n.locale)
      @sections = row_sections({ "in-progress" => @groups.in_progress, "recent" => @groups.recent }, path: market_my_bids_path, keep_empty: true)
      @suspended = Game::Market::MarketState.call.suspended?
      return render(formats: :turbo_stream) if next_rows?

      load_desk
      render formats: :html
    end
  end
end
