module Game
  module AnimatedAvatar
    def self.call(player)
      PlayerState.where(player_id: player.id, avatar_animated: true).exists?
    end
  end
end
