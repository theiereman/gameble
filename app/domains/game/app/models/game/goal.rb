module Game
  class Goal < ApplicationRecord
    self.table_name = "game_goals"

    belongs_to :custom_set, class_name: "Game::CustomSet", optional: true

    def self.drop_unpublished(season_id)
      sets = Catalog::SetFacts.call.arel_table
      published = Catalog::SetFacts.call.of_season(season_id).where(sets[:kind].eq(arel_table[:set_kind]).and(sets[:key].eq(arel_table[:set_key])))
      where.not(set_kind: nil).where(published.arel.exists.not).delete_all
    end
  end
end
