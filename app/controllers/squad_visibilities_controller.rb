class SquadVisibilitiesController < ApplicationController
  include SquadLookup

  throttle_player to: 10, only: :update, path: -> { own_squad_path }, alert: "squads.visibility.throttled"

  def update
    squad = squad_by_token
    return redirect_gone_squad if squad.nil?

    authorize squad, :visibility?, policy_class: SquadPolicy
    visibility = params[:visibility].to_s
    result = Game::Squads::SetSquadVisibility.new.call(player: current_player, visibility:)
    if result.success?
      flash[:notice] = visibility == "private" ? t("squads.visibility.now_private") : t("squads.visibility.now_public")
    else
      flash[:alert] = Game::Squads::SetSquadVisibility.failure_message(result.failure)
    end
    redirect_to squad_settings_path(token: squad.token), status: :see_other
  end
end
