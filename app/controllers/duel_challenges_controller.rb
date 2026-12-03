class DuelChallengesController < ApplicationController
  include TradeProposals

  def create
    authorize :duel, :challenge?, policy_class: DuelPolicy
    stake = staked_sides
    return failed(Game::ChallengeFriend, stake, duels_path) if stake.failure?

    result = Game::ChallengeFriend.new.call(player: current_player, friend_token: params[:friend_token], stake: stake.value!, days: shot_days,
      deck_token: params[:deck_token].presence)
    return failed(Game::ChallengeFriend, result, duels_path) if result.failure?

    redirect_to duel_path(token: result.value!.token), status: :see_other
  end

  def accept
    duel = challenged(:accept?)
    result = Game::AcceptChallenge.new.call(player: current_player, token: duel.token, move_number: move_number)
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

  def launch
    duel = challenged(:launch?)
    result = Game::LaunchDuel.new.call(player: current_player, token: duel.token, move_number: move_number)
    return failed(Game::LaunchDuel, result, duels_path) if result.failure?

    redirect_to duel_path(token: duel.token), status: :see_other
  end

  def withdraw
    duel = challenged(:withdraw?)
    result = Game::WithdrawChallenge.new.call(player: current_player, token: duel.token, move_number: move_number)
    return failed(Game::WithdrawChallenge, result, duel_path(token: duel.token)) if result.failure?

    redirect_to duels_path, status: :see_other
  end

  private
    def staked_sides
      friend = Accounts::PlayerByToken.call(params[:friend_token])
      fields = stake_fields
      return Dry::Monads::Success(nil) unless friend && (fields.key?(:give) || fields.key?(:take))

      sent_sides(friend, fields).bind { |sides| Dry::Monads::Success(sides.values.all?(&:empty?) ? nil : sides) }
    end

    # The sheet names each friend's stake fields after them, so only the chosen friend's count.
    def stake_fields = params.dig(:stakes, params[:friend_token].to_s) || params

    def shot_days
      return if params[:mode] == "live" || params[:days].blank?

      Integer(params[:days].to_s, exception: false).to_i
    end

    def challenged(action) = authorize(Game::DuelByToken.call(params[:token]) || :duel, action, policy_class: DuelPolicy)

    def move_number = Integer(params[:move_number], exception: false)

    def failed(operation, result, location)
      redirect_to location, alert: operation.failure_message(result.failure), status: :see_other
    end
end
