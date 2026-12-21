class StaffQueueTiesController < ApplicationController
  include StaffQueueDecisions

  LIST_REFRESHING = %i[tie_already_reviewed tie_not_found].freeze

  def linked = decide(:linked)
  def unlinked = decide(:unlinked)

  private
    def decide(decision)
      authorize :staff_queue_tie, :"#{decision}?"

      result = Game::Market::ReviewTie.new.call(player: current_player, account_token: params[:account_token], other_token: params[:other_token], decision: decision.to_s)
      @token = "#{params[:account_token]}-#{params[:other_token]}"
      answer_decision(outcome_of(result))
    end

    def outcome_of(result)
      return :decided if result.success? || LIST_REFRESHING.include?(result.failure)

      Game::Market::ReviewTie.failure_message(result.failure)
    end
end
