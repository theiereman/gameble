class CustomSetCopiesController < ApplicationController
  throttle_player to: 20, only: :create, path: -> { library_path }, alert: "custom_sets.throttled"

  def create
    authorize :custom_set_copy, :create?
    result = Game::CopyCustomSet.new.call(player: current_player, token: params[:set_token])
    return redirect_to(custom_set_path(token: result.value!.token), status: :see_other) if result.success?

    refuse(result.failure)
  end

  private
    def refuse(code)
      raise ActiveRecord::RecordNotFound if code == :custom_set_not_found

      message = code == :too_few_games ? t("custom_set_copies.create.too_few_games") : Game::CopyCustomSet.failure_message(code)
      redirect_to brother_custom_set_path(params[:token], params[:set_token]), alert: message, status: :see_other
    end
end
