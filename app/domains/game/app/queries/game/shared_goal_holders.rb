module Game
  module SharedGoalHolders
    def self.of_set(custom_set_id) = shared.where(custom_set_id:).distinct.pluck(:player_id)

    def self.around(player_ids)
      shared.where(player_id: player_ids).or(shared.where(game_custom_sets: { player_id: player_ids })).distinct.pluck(:player_id)
    end

    def self.shared = Goal.joins(:custom_set).where("game_goals.player_id <> game_custom_sets.player_id")
    private_class_method :shared
  end
end
