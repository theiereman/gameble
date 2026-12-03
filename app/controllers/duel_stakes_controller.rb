class DuelStakesController < ApplicationController
  include TradeProposals

  def show
    authorize :duel, :challenge?, policy_class: DuelPolicy
    friend = befriended(params[:friend_token]) or raise ActiveRecord::RecordNotFound

    render partial: "duels/stake_fields", locals: { sheet: DuelChallengeSheet.new(current_player, locale: I18n.locale), friend: }
  end
end
