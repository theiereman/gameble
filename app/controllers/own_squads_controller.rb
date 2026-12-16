class OwnSquadsController < ApplicationController
  def show
    authorize :squad, :show?

    squad = Game::SquadMembership.squad_of(current_player)
    redirect_to squad ? squad_path(token: squad.token) : squads_path
  end
end
