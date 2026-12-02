class DuelSeensController < ApplicationController
  def create
    duel = authorize(Game::DuelByToken.call(params[:token]) || :duel, :see?, policy_class: DuelPolicy)
    Game::SeeDuelShots.new.call(player: current_player, token: duel.token)
    redirect_to duel_path(token: duel.token), status: :see_other
  end
end
