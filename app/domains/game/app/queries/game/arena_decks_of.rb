module Game
  module ArenaDecksOf
    def self.call(player) = ArenaDeck.where(player_id: player.id).order(updated_at: :desc, id: :desc)

    def self.find(player, token) = (call(player).find_by(token:) if token.is_a?(String))
  end
end
