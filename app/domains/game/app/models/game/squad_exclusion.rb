module Game
  class SquadExclusion < ApplicationRecord
    self.table_name = "game_squad_exclusions"

    belongs_to :squad, class_name: "Game::Squad"
  end
end
