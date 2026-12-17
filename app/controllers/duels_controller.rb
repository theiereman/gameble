class DuelsController < ApplicationController
  def show
    authorize :duel, :show?
    if params[:friend].present?
      flash[:challenge_friend] = params[:friend].to_s.first(64)
      flash[:challenge_days] = params[:days].to_s.first(2) if params[:days].present?
      return redirect_to duels_path
    end

    @decks = DuelDecks.for(current_player, locale: I18n.locale)
    @history = DuelHistory.new(current_player)
    @agenda = DuelsAgenda.new(current_player)
    @challenge = DuelChallengeSheet.new(current_player, decks: @decks, picked: flash[:challenge_friend], days: flash[:challenge_days])
    @waiting = DuelChallenge.sent(current_player, flash[:challenge_sent], locale: I18n.locale)
    @landing = flash[:deck_deleted] ? "" : nil
  end

  def play
    duel = authorize(Game::DuelByToken.call(params[:token]) || :duel, :play?, policy_class: DuelPolicy)
    seat = duel.seat_of(current_player)
    case duel.kind
    when :rounds then @screen = DuelScreen.new(duel, seat, locale: I18n.locale)
    when :shooting then show_shooting_duel(duel, seat)
    when :lanes then show_lanes_duel(duel, seat)
    when :arena then show_arena_duel(duel, seat)
    end
  end

  private
    def show_shooting_duel(duel, seat)
      return show_challenge(duel, seat) if challenging?(duel)
      return redirect_to(duels_path) if duel.state == "active"

      @shooting_result = ShootingResult.new(duel, seat, locale: I18n.locale) if duel.state == "finished"
    end

    def show_lanes_duel(duel, seat)
      return show_challenge(duel, seat) if challenging?(duel)
      return redirect_to(duels_path) unless duel.started?

      @lanes_board = LanesBoard.new(duel, seat, locale: I18n.locale)
    end

    def show_arena_duel(duel, seat)
      return show_challenge(duel, seat) if challenging?(duel)
      return redirect_to(duels_path) unless duel.started?

      @arena_board = ArenaBoard.new(duel, seat, locale: I18n.locale)
    end

    def challenging?(duel) = Game::DuelClock::CHALLENGE_STATES.include?(duel.state)

    def show_challenge(duel, seat)
      return redirect_to(duels_path) if seat.status == "left"

      @challenge = DuelChallenge.new(duel, seat, locale: I18n.locale)
    end
end
