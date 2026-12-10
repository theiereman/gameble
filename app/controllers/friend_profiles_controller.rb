class FriendProfilesController < ApplicationController
  def show
    authorize :friend, :show?

    @owner = Accounts::PlayerByToken.call(params[:token])
    unless Game::FriendshipBetween.call(current_player, @owner) && Game::ProfileAccess.visible?(current_player, @owner, staff_sees_all: false)
      return render :unavailable, status: :not_found
    end

    @presence = Game::FriendsPresence.of(@owner)
    @owner_title = Game::ActiveProfileTitle.call(@owner)
    @trades_closed = :own_profile_private unless Game::ProfileAccess.open_to_friends?(current_player)
    @open_trade_count = Game::OpenTradeCountsByFriend.call(current_player).fetch(@owner.id, 0)
    @head_to_head = Game::DuelRecord.against(current_player, [ @owner ]).fetch(@owner.id)
    @distinct_cards = Game::HeldGames.count(@owner)
  end
end
