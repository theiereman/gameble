# The weekly goal and who contributed to it.
module WeeklyRecords
  def week_start_of(time) = Game::WeeklyGoal.week_start(time)
  def weekly_goal!(week_start:, total:, target:) = Game::WeeklyGoal.create!(week_start:, total:, target:)
  def weekly_contribution!(player, week_start:, openings:) = Game::WeeklyContribution.create!(player_id: player.id, week_start:, openings:)
  def contributed_week_of(player) = Game::WeeklyContribution.where(player_id: player.id).pick(:week_start)
  def weekly_contributor?(player) = Game::WeeklyContribution.exists?(player_id: player.id)
end
