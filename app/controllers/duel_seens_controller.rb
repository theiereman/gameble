class DuelSeensController < ApplicationController
  def create
    duel = authorize(Game::DuelByToken.call(params[:token]) || :duel, :see?, policy_class: DuelPolicy)
    result = Game::SeeDuelTurns.new.call(player: current_player, token: duel.token, turn: Integer(params[:turn].to_s, exception: false).to_i)
    head result.success? ? :no_content : :unprocessable_content
  end
end
