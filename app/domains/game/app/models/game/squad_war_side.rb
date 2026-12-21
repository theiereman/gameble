module Game
  class SquadWarSide < ApplicationRecord
    self.table_name = "game_squad_war_sides"

    belongs_to :war, class_name: "Game::SquadWar", inverse_of: :sides
    belongs_to :squad, class_name: "Game::Squad"
    has_many :members, class_name: "Game::SquadWarMember", foreign_key: :side_id, inverse_of: :side, dependent: nil

    def won? = war.winner_side_id == id

    def scored_by_share? = !share.nil?

    def score = share || fronts_won
  end
end
