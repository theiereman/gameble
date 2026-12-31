class DuelChallengesController < ApplicationController
  def create
    authorize :duel, :challenge?, policy_class: DuelPolicy
    result = Game::ChallengeFriend.new.call(player: current_player, friend_token: params[:friend_token], days: days_per_turn,
      deck_token: params[:deck_token].presence)
    return failed(Game::ChallengeFriend, result, duels_path) if result.failure?

    flash[:challenge_sent] = result.value!.token
    redirect_to duels_path, status: :see_other
  end

  def show
    duel = challenged(:wait?)
    challenge = DuelChallenge.new(duel, duel.seat_of(current_player), locale: I18n.locale)
    deck = DuelDecks.for(current_player, locale: I18n.locale).choices.find { it.token == challenge.deck_token }
    render partial: "duels/challenge_sent", locals: { challenge:, deck: }
  end

  def accept
    duel = challenged(:accept?)
    result = Game::AcceptChallenge.new.call(player: current_player, token: duel.token, move_number: move_number,
      deck_token: params[:deck_token].presence)
    return failed(Game::AcceptChallenge, result, duels_path) if result.failure?

    redirect_to duel_path(token: duel.token), status: :see_other
  end

  def decline
    duel = challenged(:refuse?)
    result = Game::RefuseChallenge.new.call(player: current_player, token: duel.token, move_number: move_number)
    return failed(Game::RefuseChallenge, result, duels_path) if result.failure?

    redirect_back_or_to duels_path, status: :see_other
  end

  def cancel
    duel = challenged(:cancel?)
    result = Game::CancelChallenge.new.call(player: current_player, token: duel.token, move_number: move_number)
    return failed(Game::CancelChallenge, result, duel_path(token: duel.token)) if result.failure?

    redirect_to duels_path, status: :see_other
  end

  private
    def days_per_turn
      return if params[:mode] == "live" || params[:days].blank?

      Integer(params[:days].to_s, exception: false).to_i
    end

    def challenged(action) = authorize(Game::DuelByToken.call(params[:token]) || :duel, action, policy_class: DuelPolicy)

    def move_number = Integer(params[:move_number], exception: false)

    def failed(operation, result, location)
      redirect_to location, alert: operation.failure_message(result.failure), status: :see_other
    end
end
