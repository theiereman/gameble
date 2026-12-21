module Game
  class SquadWarMember < ApplicationRecord
    self.table_name = "game_squad_war_members"

    belongs_to :side, class_name: "Game::SquadWarSide", inverse_of: :members
  end
end
