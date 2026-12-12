class DuelPlacementsController < ApplicationController
  def create
    duel = authorize(Game::DuelByToken.call(params[:token]) || :duel, :place?, policy_class: DuelPolicy)
    result = Game::PlaceCards.new.call(player: current_player, token: duel.token, turn: integer(params[:turn]), cards: placed_cards)
    return redirect_to duel_path(token: duel.token), status: :see_other, alert: Game::PlaceCards.failure_message(result.failure) if result.failure?

    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.replace("duel-board", partial: "duels/lanes/board", locals: { board: placed_board(duel) }) }
      format.html { redirect_to duel_path(token: duel.token), status: :see_other }
    end
  end

  private
    def placed_board(duel)
      duel = Game::DuelByToken.call(duel.token)
      LanesBoard.new(duel, duel.seat_of(current_player), locale: I18n.locale)
    end

    def placed_cards
      Array(params.permit(cards: %i[card lane])[:cards]).map { { card: integer(it[:card]), lane: integer(it[:lane]) } }
    end

    def integer(value) = Integer(value, exception: false)
end
