class MissionCapsulesController < ApplicationController
  include MissionsStreaming

  throttle_player to: 5, only: :create, path: -> { home_path }, alert: "mission_capsules.create.throttled"

  def create
    authorize :mission_capsule, :create?

    result = Game::Missions::CollectCapsule.new.call(player: current_player, mission: params[:mission], period_start: day)
    if result.success?
      answer_collection(collected: params[:mission], message: t("mission_capsules.create.collected"), tone: :notice)
    else
      answer_collection(collected: nil, message: Game::Missions::CollectCapsule.failure_message(result.failure), tone: :alert)
    end
  end

  private
    def day
      Date.iso8601(params[:day])
    rescue Date::Error
      nil
    end
end
