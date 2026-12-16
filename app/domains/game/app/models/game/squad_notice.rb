module Game
  class SquadNotice < ApplicationRecord
    self.table_name = "game_squad_notices"

    KINDS = %w[war_started war_result removed invitation name_hidden].freeze

    def self.write(player_id, kind, subject_token)
      upsert({ player_id:, kind:, subject_token:, created_at: Time.current }, unique_by: %i[player_id kind subject_token])
    end
  end
end
