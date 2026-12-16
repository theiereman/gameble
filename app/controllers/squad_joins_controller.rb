class SquadJoinsController < ApplicationController
  throttle_player to: 20, only: :create, path: -> { squads_path }, alert: "squads.join.throttled"

  def create
    squad = Game::Squads::SquadByToken.call(params[:token])
    return gone_squad if squad.nil?

    authorize squad, :join?, policy_class: SquadPolicy
    result = Game::Squads::JoinSquad.new.call(player: current_player, squad_token: squad.token)
    if result.success?
      flash[:toast_title] = t("squads.join.title")
      flash[:notice] = t("squads.join.text", name: Game::Squads::DisplayName.call(squad))
    else
      flash[:alert] = Game::Squads::JoinSquad.failure_message(result.failure)
    end
    redirect_to squad_path(token: squad.token), status: :see_other
  end

  private
    def gone_squad
      authorize :squad, :show?
      redirect_to squads_path, alert: Game::Squads::JoinSquad.failure_message(:squad_dissolved), status: :see_other
    end
end
