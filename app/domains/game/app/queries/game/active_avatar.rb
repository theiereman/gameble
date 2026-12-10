module Game
  module ActiveAvatar
    Portrait = Data.define(:avatar, :animated) do
      def icon = animated ? avatar.animated_icon : avatar.icon
    end

    def self.call(player)
      for_players([ player ]).fetch(player.id)
    end

    def self.for_players(players)
      portraits(players).transform_values(&:avatar)
    end

    def self.portraits(players)
      ids = players.map(&:id).uniq
      dressed = PlayerState.where(player_id: ids).merge(PlayerState.where.not(active_avatar: nil).or(PlayerState.where(avatar_animated: true)))
        .pluck(:player_id, :active_avatar, :avatar_animated)
      chosen = dressed.to_h { |id, key, _| [ id, AvatarCatalog.find(key) ] }.compact
      animated = dressed.select(&:last).to_set(&:first)
      administrators = administrators_among(chosen.select { |_, avatar| avatar.administrator_only }.keys)
      ids.index_with { |id| Portrait.new(avatar: wearable(chosen[id], administrator: administrators.include?(id)), animated: animated.include?(id)) }
    end

    def self.administrators_among(ids)
      ids.empty? ? Set.new : Accounts::PlayerDirectory.call.administrator.where(id: ids).pluck(:id).to_set
    end

    def self.wearable(avatar, administrator:)
      return AvatarCatalog.default if avatar.nil? || (avatar.administrator_only && !administrator)

      avatar
    end
  end
end
