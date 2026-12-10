# Game's jobs, run or asked about from outside the domain.
module GameJobs
  def grant_achievements!(player) = Game::GrantAchievementsJob.perform_now(player.id)
  def sum_weekly_goal! = Game::SumWeeklyGoalJob.new.perform
  def heal_banks_queue = Game::HealBanksJob.new.queue_name
  def players_without_a_friend_code = Game::BackfillFriendCodesJob.players_without_a_code
  def players_without_a_state_row = Game::BackfillPlayerStatesJob.players_without_a_row

  # [ job name, whether it enqueues after commit ]
  def game_job_commit_settings
    [ Game::HealBanksJob, Game::BackfillPlayerStatesJob ].map { [ it.name, it.enqueue_after_transaction_commit ] }
  end
end
