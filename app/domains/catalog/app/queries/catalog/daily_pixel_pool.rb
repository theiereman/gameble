module Catalog
  module DailyPixelPool
    TIERS = [ :epic, :legendary ].freeze
    ADULT = "adult".freeze

    def self.call(season_id)
      CardSeason.of_published_seasons.where(season_id:, rarity: TIERS)
        .where("catalog_card_seasons.main_theme IS NULL OR catalog_card_seasons.main_theme <> ?", ADULT)
        .order(:id).pluck(:id)
    end
  end
end
