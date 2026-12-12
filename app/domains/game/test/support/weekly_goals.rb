# The weekly goal, who contributed to it and the rewards it gave.
module WeeklyGoals
  def week_of(time) = Game::WeeklyGoal.week_start(time)
  def insert_weekly_goal!(**row) = Game::WeeklyGoal.insert!(row)

  def ensure_weekly_goal!(week_start:, total:, target:)
    Game::WeeklyGoal.find_or_create_by!(week_start:) { it.assign_attributes(total:, target:) }
  end

  def weekly_contribution!(player, week_start:, openings: 1)
    Game::WeeklyContribution.create!(player_id: player.id, week_start:, openings:)
  end

  def insert_weekly_contribution!(**row) = Game::WeeklyContribution.insert!(row)
  def sum_weekly_goal! = Game::SumWeeklyGoalJob.new.perform
  def goal_reward!(player, week_start:) = Game::GoalReward.create!(player_id: player.id, week_start:)
  def goal_reward_pack_ids(player) = Game::GoalReward.where(player_id: player.id).pluck(:pack_id)
  def contributed_week_of(player) = Game::WeeklyContribution.where(player_id: player.id).pick(:week_start)
  def weekly_contributor?(player) = Game::WeeklyContribution.exists?(player_id: player.id)
  def weekly_contribution_count = Game::WeeklyContribution.count

  def weekly_goal!(week_start:, total:, target:) = Game::WeeklyGoal.create!(week_start:, total:, target:)

  def change_weekly_goal!(week_start, total:, target: nil) = Game::WeeklyGoal.where(week_start:).update_all({ total:, target: }.compact)
end
