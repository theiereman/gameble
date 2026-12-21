class ServiceNoteFoldsController < ApplicationController
  RATE_LIMIT_WINDOW = 1.minute

  rate_limit to: 60, within: RATE_LIMIT_WINDOW, only: :create,
    by: -> { current_player&.id || request.remote_ip }, with: :throttled

  def create
    authorize :service_note_fold, :create?

    folded = ActiveModel::Type::Boolean.new.cast(params[:folded]) == true
    result = Accounts::FoldServiceNote.new.call(player_id: current_player.id, note_id: params[:note], folded:)
    head(result.success? ? :no_content : :unprocessable_content)
  end

  private
    def throttled
      response.headers["Retry-After"] = RATE_LIMIT_WINDOW.to_i.to_s
      head :too_many_requests
    end
end
