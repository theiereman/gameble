class DuelShotsController < ApplicationController
  def create
    duel = authorize(Game::DuelByToken.call(params[:token]) || :duel, :shoot?, policy_class: DuelPolicy)
    result = Game::Shoot.new.call(player: current_player, token: duel.token, move_number: integer(:move_number), card: integer(:card),
      target: integer(:target), shot_token: params[:shot_token].to_s.first(Game::DuelShot::TOKEN_LENGTH),
      seum: params[:seum] == "1")
    redirect_to duel_path(token: duel.token), status: :see_other, **(result.failure? ? { alert: Game::Shoot.failure_message(result.failure) } : {})
  end

  private
    def integer(name) = Integer(params[name], exception: false)
end
