module Game
  class SquadMember < ApplicationRecord
    self.table_name = "game_squad_members"

    belongs_to :squad, class_name: "Game::Squad", inverse_of: :members
  end
end
