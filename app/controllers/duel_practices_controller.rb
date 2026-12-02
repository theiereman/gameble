class DuelPracticesController < ApplicationController
  def create
    authorize :duel, :practice?, policy_class: DuelPolicy
    result = Game::StartPracticeDuel.new.call(player: current_player)
    return redirect_to duels_path, alert: Game::StartPracticeDuel.failure_message(result.failure), status: :see_other if result.failure?

    redirect_to duel_path(token: result.value!.token), status: :see_other
  end
end
