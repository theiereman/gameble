class WaitingMissionCapsulesController < ApplicationController
  include MissionsStreaming

  throttle_player to: 5, only: :create, path: -> { home_path }, alert: "mission_capsules.create.throttled"

  def create
    authorize :mission_capsule, :create?

    result = Game::Missions::CollectWaiting.new.call(player: current_player)
    if result.success?
      answer_collection(collected: "waiting", message: t("waiting_mission_capsules.create.collected", count: result.value!.size), tone: :notice)
    else
      answer_collection(collected: nil, message: Game::Missions::CollectWaiting.failure_message(result.failure), tone: :alert)
    end
  end
end
