# Finished missions, written, read and counted straight.
module MissionRecords
  def mission_completion!(player, mission, day: Time.current.utc.to_date, at: Time.current, pack: nil)
    Game::MissionCompletion.create!(player_id: player.id, mission:, period_start: day, completed_at: at, pack_id: pack&.id)
  end

  def mission_completions(player) = Game::MissionCompletion.where(player_id: player.id).order(:id)
  def mission_completion_count(player) = mission_completions(player).count
  def mission_packs(player) = Game::Pack.where(player_id: player.id).daily_mission
  def mission_pack_count(player) = mission_packs(player).count
  def mission_completion_jobs = enqueued_jobs.select { it["job_class"] == "Game::Missions::CompleteJob" }
end
