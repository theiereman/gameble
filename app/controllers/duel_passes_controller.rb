class DuelPassesController < ApplicationController
  def create
    duel = authorize(Game::DuelByToken.call(params[:token]) || :duel, :pass?, policy_class: DuelPolicy)
    result = Game::PassTurn.new.call(player: current_player, token: duel.token, move_number: Integer(params[:move_number], exception: false))
    redirect_to duel_path(token: duel.token), status: :see_other, **(result.failure? ? { alert: Game::PassTurn.failure_message(result.failure) } : {})
  end
end
