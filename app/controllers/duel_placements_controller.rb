class DuelPlacementsController < ApplicationController
  def create
    duel = authorize(Game::DuelByToken.call(params[:token]) || :duel, :place?, policy_class: DuelPolicy)
    result = Game::PlaceCards.new.call(player: current_player, token: duel.token, turn: integer(params[:turn]), cards: placed_cards)
    return redirect_to duel_path(token: duel.token), status: :see_other, alert: Game::PlaceCards.failure_message(result.failure) if result.failure?

    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.replace("duel-board", **placed_board(duel)) }
      format.html { redirect_to duel_path(token: duel.token), status: :see_other }
    end
  end

  private
    def placed_board(duel)
      duel = Game::DuelByToken.call(duel.token)
      seat = duel.seat_of(current_player)
      return { partial: "duels/arena/board", locals: { board: ArenaBoard.new(duel, seat, locale: I18n.locale) } } if duel.arena?

      { partial: "duels/lanes/board", locals: { board: LanesBoard.new(duel, seat, locale: I18n.locale) } }
    end

    def placed_cards
      Array(params.permit(cards: %i[card lane slot])[:cards]).map do |placed|
        { card: integer(placed[:card]), lane: integer(placed[:lane]), slot: integer(placed[:slot]) }.compact
      end
    end

    def integer(value) = Integer(value, exception: false)
end
