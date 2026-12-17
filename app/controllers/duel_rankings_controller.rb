class DuelRankingsController < ApplicationController
  def show
    authorize :duel, :show?, policy_class: DuelPolicy
    @ranking = SeasonLadder.new(current_player)
  end
end
