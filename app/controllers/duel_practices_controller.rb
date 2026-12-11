class DuelPracticesController < ApplicationController
  def create
    authorize :duel, :practice?, policy_class: DuelPolicy
    result = Game::StartPracticeDuel.new.call(player: current_player, deck_token: params[:deck_token].presence)
    return redirect_to duels_path, alert: Game::StartPracticeDuel.failure_message(result.failure), status: :see_other if result.failure?

    redirect_to duel_path(token: result.value!.token), status: :see_other
  end

  # A practice duel left behind ends; one already over has nothing to end.
  def leave
    authorize :duel, :practice?, policy_class: DuelPolicy
    Game::EndPracticeDuel.new.call(player: current_player, token: params[:token])
    head :no_content
  end
end
