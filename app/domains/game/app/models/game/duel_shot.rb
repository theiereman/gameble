module Game
  class DuelShot < ApplicationRecord
    self.table_name = "game_duel_shots"

    TOKEN_LENGTH = 24

    belongs_to :duel, class_name: "Game::Duel", inverse_of: :shots
  end
end
