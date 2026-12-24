module Game
  module FollowedCustomSets
    LIMIT = CustomSetFollow::LIMIT

    def self.call(player, limit: nil)
      return [] if player.nil?

      ListedCustomSets.entries(player, of(player).joins(:follows).where(game_custom_set_follows: { player_id: player.id }).order("game_custom_set_follows.id DESC").limit(limit))
    end

    def self.of(player)
      SharedCustomSets.visible_to(player).where(id: CustomSetFollow.where(player_id: player.id).select(:custom_set_id))
    end

    def self.follows?(player, token) = of(player).exists?(token:)
  end
end
