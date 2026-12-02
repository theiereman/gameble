class OwnProfilesController < ApplicationController
  include ProfileLoading
  include TitleSheetLoading
  include OwnMetricsLoading

  def show
    authorize :own_profile, :show?
    load_profile(current_player)
    load_own_metrics(current_player)
    @card_backs = Game::CardBackShelf.call(current_player)
    @avatars = Game::AvatarShelf.call(current_player)
    load_title_sheet
    @fortune = Game::FortuneStanding.call(current_player, period: :week)
  end
end
