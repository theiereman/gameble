class CustomSetFollowsController < ApplicationController
  throttle_player to: 20, only: %i[create destroy], path: -> { library_path }, alert: "custom_sets.throttled"

  def create
    authorize :custom_set_follow, :create?
    answer(Game::FollowCustomSet)
  end

  def destroy
    authorize :custom_set_follow, :destroy?
    answer(Game::UnfollowCustomSet)
  end

  private
    def answer(operation)
      result = operation.new.call(player: current_player, token: params[:set_token])
      raise ActiveRecord::RecordNotFound if result.failure? && result.failure == :custom_set_not_found
      return redirect_refused(operation, result, album_path) if result.failure?

      redirect_to album_path, status: :see_other
    end

    def album_path = helpers.shared_custom_set_path(params[:token], params[:set_token], author_cards: params[:cards_of] == "author")
end
