module Game
  class SquadWar < ApplicationRecord
    self.table_name = "game_squad_wars"

    DURATION = 7.days

    has_secure_token :token, length: 24

    has_many :sides, class_name: "Game::SquadWarSide", foreign_key: :war_id, inverse_of: :war, dependent: nil

    scope :running, -> { where(status: "running") }
    scope :settled, -> { where(status: "settled") }

    def settled? = status == "settled"

    def opponent_of(squad) = Squad.find(sides.where.not(squad_id: squad.id).pick(:squad_id))
  end
end
