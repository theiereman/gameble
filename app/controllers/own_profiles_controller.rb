class OwnProfilesController < ApplicationController
  include ProfileLoading
  include TitleSheetLoading

  def show
    authorize :own_profile, :show?
    load_profile(current_player)
    @card_backs = Game::CardBackShelf.call(current_player)
    @menu_themes = Game::MenuThemeShelf.call(current_player)
    @avatars = Game::AvatarShelf.call(current_player)
    load_title_sheet(1)
    @fortune = Game::FortuneStanding.call(current_player, period: :week)
  end
end
