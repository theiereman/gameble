module Game
  class SquadSitOut < ApplicationRecord
    self.table_name = "game_squad_sit_outs"

    REASONS = %w[ineligible odd].freeze
  end
end
