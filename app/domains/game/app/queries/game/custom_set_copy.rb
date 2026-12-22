module Game
  module CustomSetCopy
    def self.token(player, shown_token)
      root_token = CustomSet.where(token: shown_token).pick(Arel.sql("COALESCE(original_token, token)"))
      sets = CustomSet.custom.where(player_id: player.id)
      sets.where(token: root_token).or(sets.where(original_token: root_token)).order(:id).pick(:token) if root_token
    end
  end
end
