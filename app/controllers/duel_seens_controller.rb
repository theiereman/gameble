class DuelSeensController < ApplicationController
  def create
    duel = authorize(Game::DuelByToken.call(params[:token]) || :duel, :see?, policy_class: DuelPolicy)
    return see_turns(duel) if duel.lanes?

    Game::SeeDuelShots.new.call(player: current_player, token: duel.token)
    redirect_to duel_path(token: duel.token), status: :see_other
  end

  private
    def see_turns(duel)
      result = Game::SeeDuelTurns.new.call(player: current_player, token: duel.token, turn: Integer(params[:turn].to_s, exception: false).to_i)
      head result.success? ? :no_content : :unprocessable_content
    end
end
