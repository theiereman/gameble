class MissionCapsulesController < ApplicationController
  include MissionsStreaming

  throttle_player to: 5, only: :create, path: -> { home_path }, alert: "mission_capsules.create.throttled"

  def create
    authorize :mission_capsule, :create?

    result = Game::Missions::CollectCapsule.new.call(player: current_player, mission: params[:mission], period_start: day)
    tone = result.success? ? :notice : :alert
    message = result.success? ? t("mission_capsules.create.collected") : Game::Missions::CollectCapsule.failure_message(result.failure)

    respond_to do |format|
      format.turbo_stream { load_missions_stream(collected: (params[:mission] if result.success?), message:, tone:) }
      format.html { redirect_back_or_to home_path, tone => message, status: :see_other }
    end
  end

  private
    def day
      Date.iso8601(params[:day])
    rescue Date::Error
      nil
    end
end
