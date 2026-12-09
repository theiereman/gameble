module Game
  module MenuThemes
    DEFAULT = "default".freeze
    KEYS = CardBacks::THEME_KEYS
    SET_KIND = "theme".freeze
    SET_KEY = "sets.key".freeze

    def self.held(player)
      completed_sets(player).distinct.pluck(SET_KEY)
    end

    def self.active(player) = player.menu_theme.presence_in(KEYS)

    def self.completed_sets(player)
      SetTier.where(player_id: player.id, tier: Catalog::TierTable::COMPLETE)
        .joins("JOIN (#{Catalog::Relations.sets.facts.to_sql}) AS sets ON sets.id = game_set_tiers.set_id")
        .where(sets: { kind: SET_KIND, key: KEYS })
    end

    private_class_method :completed_sets
  end
end
