module Game
  # A step for another domain's handler: the goals these players have reached are dropped.
  module DropReachedGoals
    def self.call(player_ids)
      players = Accounts::PlayerDirectory.call.where(id: Goal.where(player_id: player_ids).select(:player_id))
      reached = players.flat_map { |player| GoalNeeds.call(player).select(&:complete?).map(&:goal_id) }
      return if reached.none?

      PlayerState.count_goals_completed(Goal.where(id: reached).group(:player_id).count)
      Goal.where(id: reached).delete_all
    end
  end
end
