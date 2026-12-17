class FriendsController < ApplicationController
  throttle_player to: 20, only: :remove, path: -> { friends_path }, alert: "friends.throttled"

  def show
    authorize :friend, :show?
    @friend_code = Game::FriendCodeOf.call(current_player)
    @referral = Game::ReferralProgress.call(current_player)
    connected = Game::FriendsPresence.call(current_player)
    @squadmate_ids = Game::Connections.ids_for(current_player, kinds: [ :squadmate ]).to_set
    @friend_ids = Game::Connections.ids_for(current_player, kinds: [ :friend ]).to_set
    @squadmates, @friends = connected.partition { @squadmate_ids.include?(it.player.id) }
    @squad = Game::SquadMembership.squad_of(current_player)
    @friend_crests = Game::Squads::CrestsOf.for(@friends.reject { it.state == :private }.map(&:player), viewer: current_player)
    @friend_squads = Game::Squads::SquadsToJoin.of_friends(current_player)
    @supporters = Game::SupporterStatus.for_players(connected.map(&:player))
    @invitations = Game::InvitationsOf.call(current_player)
    @open_trade_counts = Game::OpenTradeCountsByFriend.call(current_player)
  end

  def remove
    authorize :friend, :remove?

    result = Game::RemoveFriend.new.call(player: current_player, friend: Accounts::PlayerByToken.call(params[:token]))
    if result.success?
      flash[:toast_title] = t("friends.removed.title")
      flash[:notice] = t("friends.removed.text", name: helpers.friend_name(result.value!))
    else
      flash[:alert] = Game::RemoveFriend.failure_message(result.failure)
    end
    redirect_to friends_path, status: :see_other
  end
end
