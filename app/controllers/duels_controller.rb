class DuelsController < ApplicationController
  def show
    authorize :duel, :show?
    @decks = DeckList.new(current_player, locale: I18n.locale)
    @history = DuelHistory.new(current_player)
    @practice_ready = Game::FrozenDeck.for(current_player).success?
    @agenda = DuelsAgenda.new(current_player)
    @challenge = DuelChallengeSheet.new(current_player)
    @landing = flash[:deck_deleted] ? "" : nil
  end

  def play
    duel = authorize(Game::DuelByToken.call(params[:token]) || :duel, :play?, policy_class: DuelPolicy)
    seat = duel.seat_of(current_player)
    if duel.shooting?
      @board = DuelBoard.new(duel, seat, locale: I18n.locale) if duel.started?
      return redirect_to duels_path if duel.state == "challenged" && seat.status == "left"

      @challenge = DuelChallenge.new(duel, seat, locale: I18n.locale) if duel.state == "challenged"
    else
      @screen = DuelScreen.new(duel, seat, locale: I18n.locale)
    end
  end
end
