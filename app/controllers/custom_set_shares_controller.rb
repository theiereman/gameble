class CustomSetSharesController < ApplicationController
  throttle_player to: 20, only: %i[create destroy], path: -> { library_path }, alert: "custom_sets.throttled"

  def create
    authorize :custom_set_share, :create?
    answer(Game::ShowCustomSet)
  end

  def destroy
    authorize :custom_set_share, :destroy?
    answer(Game::HideCustomSet)
  end

  private
    def answer(operation)
      result = operation.new.call(player: current_player, token: params[:token])
      raise ActiveRecord::RecordNotFound if result.failure? && result.failure == :custom_set_not_found
      return redirect_refused(operation, result, custom_set_path(token: params[:token])) if result.failure?

      redirect_to custom_set_path(token: params[:token]), status: :see_other
    end
end
