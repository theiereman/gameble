class StaffQueueSetNamesController < ApplicationController
  include StaffQueueDecisions

  DECISIONS = { keep: Game::KeepCustomSetName, decline: Game::RefuseCustomSetName }.freeze

  def keep = decide(:keep)
  def decline = decide(:decline)

  private
    def decide(decision)
      authorize :staff_queue_name, :"#{decision}?"

      result = DECISIONS.fetch(decision).new.call(staff: current_player, token: params[:token].to_s, name: params[:name].to_s)
      @token = params[:token]
      answer_decision(outcome_of(result, DECISIONS.fetch(decision)))
    end

    def outcome_of(result, operation)
      return :decided if result.success? || result.failure == :custom_set_not_found

      result.failure == :name_changed ? :stale : operation.failure_message(result.failure)
    end
end
