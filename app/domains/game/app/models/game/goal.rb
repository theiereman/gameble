module Game
  class Goal < ApplicationRecord
    self.table_name = "game_goals"

    belongs_to :custom_set, class_name: "Game::CustomSet", optional: true

    def self.drop_reached(player_ids)
      players = Accounts::PlayerDirectory.call.where(id: where(player_id: player_ids).select(:player_id))
      reached = players.flat_map { |player| GoalNeeds.call(player).select(&:complete?).map(&:goal_id) }
      return if reached.none?

      PlayerState.count_goals_completed(where(id: reached).group(:player_id).count)
      where(id: reached).delete_all
    end

    def self.drop_unpublished(season_id)
      sets = Catalog::SetFacts.call.arel_table
      published = Catalog::SetFacts.call.of_season(season_id).where(sets[:kind].eq(arel_table[:set_kind]).and(sets[:key].eq(arel_table[:set_key])))
      where.not(set_kind: nil).where(published.arel.exists.not).delete_all
    end
  end
end
