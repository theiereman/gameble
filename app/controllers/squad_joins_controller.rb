class SquadJoinsController < ApplicationController
  throttle_player to: 20, only: :create, path: -> { squads_path }, alert: "squads.join.throttled"

  def create
    squad = Game::Squads::SquadByToken.call(params[:token])
    return gone_squad if squad.nil?

    authorize squad, :join?, policy_class: SquadPolicy
    result = Game::Squads::JoinSquad.new.call(player: current_player, squad_token: squad.token)
    if result.success?
      flash[:toast_title] = t("squads.join.title")
      flash[:notice] = t("squads.join.text", name: Game::Squads::DisplayName.for(squad, current_player))
      redirect_to squad_path(token: squad.token), status: :see_other
    elsif result.failure == :squad_full
      redirect_to squads_path, alert: t("squads.join.just_full"), status: :see_other
    else
      flash[:alert] = Game::Squads::JoinSquad.failure_message(result.failure)
      redirect_to squad_path(token: squad.token), status: :see_other
    end
  end

  private
    def gone_squad
      authorize :squad, :show?
      redirect_to squads_path, alert: Game::Squads::JoinSquad.failure_message(:squad_dissolved), status: :see_other
    end
end
