module Game
  class DuelStake < ApplicationRecord
    self.table_name = "game_duel_stakes"

    SIDES = %w[challenger opponent].freeze

    belongs_to :duel, class_name: "Game::Duel", inverse_of: :stakes

    scope :reserved, -> { where.not(reserved_at: nil) }
  end
end
