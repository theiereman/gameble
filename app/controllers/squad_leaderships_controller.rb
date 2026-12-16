class SquadLeadershipsController < ApplicationController
  throttle_player to: 10, only: :create, path: -> { own_squad_path }, alert: "squads.leadership.throttled"

  def create
    squad = Game::Squads::SquadByToken.call(params[:token])
    return gone_squad if squad.nil?

    authorize squad, :hand_over?, policy_class: SquadPolicy
    result = Game::Squads::HandOverSquadLeadership.new.call(player: current_player, successor_token: params[:successor])
    if result.success?
      flash[:toast_title] = t("squads.leadership.title")
      flash[:notice] = t("squads.leadership.text", name: helpers.friend_name(Accounts::PlayerByToken.call(params[:successor])))
    else
      flash[:alert] = Game::Squads::HandOverSquadLeadership.failure_message(result.failure)
    end
    redirect_to squad_settings_path(token: squad.token), status: :see_other
  end

  private
    def gone_squad
      authorize :squad, :show?
      redirect_to squads_path, alert: Game::Squads::HandOverSquadLeadership.failure_message(:squad_dissolved), status: :see_other
    end
end
