class AvatarAnimationsController < ApplicationController
  include PersonalizationRefusal

  def update
    authorize :avatar_animation, :update?
    result = Game::SetAvatarAnimation.new.call(player: current_player, animated: params[:animated] == "on")

    if result.success?
      flash[:avatar_sheet] = "open"
      refresh_or_redirect_to me_path, status: :see_other
    else
      personalization_refused(Game::SetAvatarAnimation.failure_message(result.failure), code: result.failure.to_s)
    end
  end
end
