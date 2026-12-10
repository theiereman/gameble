# Goals written and read straight.
module GoalRecords
  def own_goal(player, set_key:, set_kind: "theme", position: 1)
    Game::Goal.create!(player_id: player.id, position:, set_kind:, set_key:)
  end

  def goal_count = Game::Goal.count

  def sole_goal_id = Game::Goal.sole.id

  def goal_set_keys(player) = Game::Goal.where(player_id: player.id).order(:position).pluck(:set_key)

  def forget_goals(player) = Game::Goal.where(player_id: player.id).delete_all
end
