class OwnProfilesController < ApplicationController
  include ProfileLoading
  include TitleSheetLoading

  def show
    authorize :own_profile, :show?
    load_profile(current_player)
    progress = Game::SetBackProgress.call(current_player)
    @card_backs = Game::CardBackShelf.call(current_player, progress:)
    @menu_themes = Game::MenuThemeShelf.call(current_player, progress:)
    @avatars = Game::AvatarShelf.call(current_player)
    @supporter = Game::SupporterStatus.perks?(current_player)
    @avatar_animated = Game::AnimatedAvatar.call(current_player)
    @name_editable = Accounts::IdentitiesOf.call(current_player).none? { it.provider == "steam" }
    load_title_sheet(1)
    @fortune = Game::FortuneStanding.call(current_player, period: :week)
  end
end
