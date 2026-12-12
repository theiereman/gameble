class OwnProfileSheetsController < ApplicationController
  include TitleSheetLoading

  layout "sheet"

  def show
    authorize :own_profile, :show?
    @sheet = params[:sheet]
    send(:"load_#{@sheet}_sheet")
  end

  private
    def load_avatar_sheet
      @avatars = Game::AvatarShelf.call(current_player)
      @supporter = Game::SupporterStatus.perks?(current_player)
      @avatar_animated = Game::AnimatedAvatar.call(current_player)
    end

    def load_name_sheet
    end

    def load_back_sheet
      @card_backs = Game::CardBackShelf.call(current_player)
    end

    def load_theme_sheet
      @menu_themes = Game::MenuThemeShelf.call(current_player)
    end
end
