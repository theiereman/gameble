class WarDuelsController < ApplicationController
  def show
    authorize :war, :show?

    squad = Game::SquadMembership.squad_of(current_player)
    duel, seat = squad && Game::Squads::WarDuels.find(squad, params[:token])
    return redirect_to war_path unless duel

    @board = LanesBoard.new(duel, seat, locale: I18n.locale)
    @player = Accounts::PlayerById.call(seat.player_id)
  end
end
