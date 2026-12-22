class PlayerSetsController < ApplicationController
  include SetAlbumLoading
  include SetBoardLoading
  include GoalMarksLoading

  PAGE_SIZE = SetBoardLoading::BROWSER_PAGE_SIZE

  def index
    authorize :page, :play?
    @season = Catalog::PublishedSeason.call
    @filters = PlayerSetFilters.from(params)
    sets = Game::ListedCustomSets.call(current_player, **@filters.to_h)
    @pagy, shown = pagy(:offset, sets, limit: PAGE_SIZE, page: album_page)
    @listed = listed_set_tiles(Game::ListedCustomSets.entries(current_player, shown), season: @season)
    @goals = goal_marks.needs
    respond_to do |format|
      format.html
      format.turbo_stream
    end
  end
end
