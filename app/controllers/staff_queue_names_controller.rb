class StaffQueueNamesController < ApplicationController
  DECISIONS = { keep: Game::Squads::DismissNameFlag, decline: Game::Squads::ConfirmNameFlag }.freeze

  def keep = decide(:keep)
  def decline = decide(:decline)

  private
    def decide(decision)
      authorize :staff_queue_name, :"#{decision}?"

      result = DECISIONS.fetch(decision).new.call(staff: current_player, squad_token: params[:token].to_s, name_key: params[:name_key].to_s)
      @token = params[:token]
      respond_to do |format|
        format.turbo_stream { render(result.failure? && result.failure == :name_changed ? :stale : :decided) }
        format.html { redirect_back_or_to back_office_path, status: :see_other }
      end
    end

    def queue = @queue ||= StaffQueue.call
    helper_method :queue
end
