module Game
  class MissionCompletion < ApplicationRecord
    self.table_name = "game_mission_completions"

    scope :of_period, ->(player_id, period_start) { where(player_id:, period_start:) }

    def self.record(player_id:, mission:, period_start:, completed_at:)
      insert({ player_id:, mission:, period_start:, completed_at: }, unique_by: :index_game_mission_completions_uniqueness).any?
    end

    def collected? = pack_id.present?
  end
end
