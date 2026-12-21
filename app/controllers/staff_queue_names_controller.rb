class StaffQueueNamesController < ApplicationController
  include StaffQueueDecisions

  LIST_REFRESHING = %i[name_not_reviewable squad_not_found].freeze
  DECISIONS = { keep: Game::Squads::DismissNameFlag, decline: Game::Squads::ConfirmNameFlag }.freeze

  def keep = decide(:keep)
  def decline = decide(:decline)

  private
    def decide(decision)
      authorize :staff_queue_name, :"#{decision}?"

      result = DECISIONS.fetch(decision).new.call(staff: current_player, squad_token: params[:token].to_s, name_key: params[:name_key].to_s)
      @token = params[:token]
      answer_decision(outcome_of(result, DECISIONS.fetch(decision)))
    end

    def outcome_of(result, operation)
      return :decided if result.success? || LIST_REFRESHING.include?(result.failure)

      result.failure == :name_changed ? :stale : operation.failure_message(result.failure)
    end
end
