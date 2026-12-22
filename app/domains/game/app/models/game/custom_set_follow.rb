module Game
  class CustomSetFollow < ApplicationRecord
    self.table_name = "game_custom_set_follows"

    LIMIT = 50

    belongs_to :custom_set, class_name: "Game::CustomSet"
  end
end
