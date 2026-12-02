module TitleSheetLoading
  extend ActiveSupport::Concern

  private
    def load_title_sheet
      @owner_title = Game::WornTitle.call(current_player)
      @owner_post = Game::WornTitle.post(current_player)
      @owner_dormant = @owner_post.nil? && Game::WornTitle.dormant?(current_player)
    end
end
