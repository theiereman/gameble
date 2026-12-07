module Game
  module MenuThemes
    DEFAULT = "default".freeze
    KEYS = CardBacks::THEME_KEYS
    SET_KIND = "theme".freeze
    SET_KEY = "catalog_sets.key".freeze

    def self.held(player)
      completed_sets(player).distinct.pluck(SET_KEY)
    end

    def self.active(player)
      PlayerState.where(player_id: player.id, active_menu_theme: completed_sets(player).select(SET_KEY)).pick(:active_menu_theme)
    end

    def self.completed_sets(player)
      SetTier.where(player_id: player.id, tier: Catalog::SetTier::COMPLETE)
        .joins("JOIN catalog_sets ON catalog_sets.id = game_set_tiers.set_id")
        .where(catalog_sets: { kind: SET_KIND, key: KEYS })
    end

    private_class_method :completed_sets
  end
end
