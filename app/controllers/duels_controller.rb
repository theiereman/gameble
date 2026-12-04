class DuelsController < ApplicationController
  def show
    authorize :duel, :show?
    if params[:friend].present?
      flash[:challenge_friend] = params[:friend].to_s.first(64)
      return redirect_to duels_path
    end

    @decks = DeckList.new(current_player, locale: I18n.locale)
    @history = DuelHistory.new(current_player)
    @agenda = DuelsAgenda.new(current_player)
    @challenge = DuelChallengeSheet.new(current_player, decks: @decks, picked: flash[:challenge_friend])
    @waiting = DuelChallenge.sent(current_player, flash[:challenge_sent], locale: I18n.locale)
    @landing = flash[:deck_deleted] ? "" : nil
  end

  def play
    duel = authorize(Game::DuelByToken.call(params[:token]) || :duel, :play?, policy_class: DuelPolicy)
    seat = duel.seat_of(current_player)
    if duel.shooting?
      @board = DuelBoard.new(duel, seat, locale: I18n.locale) if duel.started?
      challenging = Game::DuelClock::CHALLENGE_STATES.include?(duel.state)
      return redirect_to duels_path if challenging && seat.status == "left"

      @challenge = DuelChallenge.new(duel, seat, locale: I18n.locale) if challenging
    else
      @screen = DuelScreen.new(duel, seat, locale: I18n.locale)
    end
  end
end
