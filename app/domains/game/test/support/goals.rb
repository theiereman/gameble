# Goals written and read straight.
module Goals
  def own_goal(player, set_key:, set_kind: "theme", position: 1)
    Game::Goal.create!(player_id: player.id, position:, set_kind:, set_key:)
  end

  def sole_goal_id = Game::Goal.sole.id
  def goal_set_keys(player) = Game::Goal.where(player_id: player.id).order(:position).pluck(:set_key)
  def forget_goals(player) = Game::Goal.where(player_id: player.id).delete_all
  def goal_count(player = nil) = Game::Goal.where({ player_id: player&.id }.compact).count
  def goal_ids(player) = Game::Goal.where(player_id: player.id).ids
  def goal_rows(player) = Game::Goal.where(player_id: player.id).order(:position).pluck(:position, :set_kind, :set_key, :custom_set_id)
end
