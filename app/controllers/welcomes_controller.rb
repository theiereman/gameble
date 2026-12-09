class WelcomesController < ApplicationController
  throttle_player to: 20, only: :seen, path: -> { home_path }, alert: "welcomes.seen.throttled"

  def seen
    authorize :welcome, :seen?

    Accounts::CloseWelcome.new.call(player_id: current_player.id).value!
    head :no_content
  end

  def destroy
    authorize :welcome, :destroy?

    Accounts::CloseWelcome.new.call(player_id: current_player.id)

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to home_path, status: :see_other }
    end
  end
end
