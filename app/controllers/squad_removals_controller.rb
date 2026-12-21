class SquadRemovalsController < ApplicationController
  include SquadLookup

  throttle_player to: 10, only: :create, path: -> { own_squad_path }, alert: "squads.removal.throttled"

  def create
    squad = squad_by_token
    return redirect_gone_squad if squad.nil?

    authorize squad, :remove?, policy_class: SquadPolicy
    member = Accounts::PlayerByToken.call(params[:member])
    result = Game::Squads::RemoveFromSquad.new.call(player: current_player, member_token: params[:member])
    if result.success?
      flash[:toast_title] = t("squads.removal.title")
      flash[:notice] = t("squads.removal.text", name: helpers.friend_name(member))
    else
      flash[:alert] = Game::Squads::RemoveFromSquad.failure_message(result.failure)
    end
    redirect_to squad_path(token: squad.token), status: :see_other
  end
end
