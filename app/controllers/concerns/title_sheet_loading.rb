module TitleSheetLoading
  extend ActiveSupport::Concern

  include ListPages

  private
    def load_title_sheet(page = params[:page])
      titles = Game::ProfileTitles.call(current_player)
      @owner_title = Game::ActiveProfileTitle.call(current_player, titles:)
      @apart_title = @owner_title if titles.index(@owner_title).to_i >= ListPages::LIST_PAGE_SIZE
      @listed_titles = titles - [ @apart_title ]
      @titles_pagy, @title_rows = list_page(@listed_titles, page)
    end
end
