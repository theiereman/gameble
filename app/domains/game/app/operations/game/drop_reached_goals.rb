module Game
  # A step for another domain's handler: the goals these players have reached are dropped.
  module DropReachedGoals
    def self.call(player_ids) = Goal.drop_reached(player_ids)
  end
end
