class DuelShotsController < ApplicationController
  def create
    duel = authorize(Game::DuelByToken.call(params[:token]) || :duel, :shoot?, policy_class: DuelPolicy)
    result = Game::Shoot.new.call(player: current_player, token: duel.token, move_number: integer(:move_number), card: integer(:card),
      target: integer(:target), shot_token: params[:shot_token].to_s.first(Game::DuelShot::TOKEN_LENGTH),
      seum: params[:seum] == "1")
    return redirect_to duel_path(token: duel.token), status: :see_other, alert: Game::Shoot.failure_message(result.failure) if result.failure?

    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.replace("duel-board", partial: "duels/board", locals: { board: shot_board(duel) }) }
      format.html { redirect_to duel_path(token: duel.token), status: :see_other }
    end
  end

  private
    def shot_board(duel)
      duel = Game::DuelByToken.call(duel.token)
      DuelBoard.new(duel, duel.seat_of(current_player), locale: I18n.locale)
    end

    def integer(name) = Integer(params[name], exception: false)
end
