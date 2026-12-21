class SquadLeavesController < ApplicationController
  throttle_player to: 10, only: :create, path: -> { own_squad_path }, alert: "squads.leave.throttled"

  def create
    authorize :squad, :leave?

    squad = Game::SquadMembership.squad_of(current_player)
    return redirect_to squads_path, status: :see_other if squad.nil?

    result = Game::Squads::LeaveSquad.new.call(player: current_player)
    if result.success?
      flash[:toast_title] = t("squads.leave.title")
      flash[:notice] = t("squads.leave.text", name: Game::Squads::DisplayName.for(squad, current_player))
      redirect_to squads_path, status: :see_other
    elsif result.failure == :not_in_squad
      redirect_to squads_path, status: :see_other
    else
      redirect_to squad_settings_path(token: squad.token), alert: Game::Squads::LeaveSquad.failure_message(result.failure), status: :see_other
    end
  end
end
