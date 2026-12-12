module Catalog
  # A card's published editions that have a rarity, the oldest season first.
  module PublishedCardEditions
    Edition = Data.define(:season_number, :rarity)

    def self.call(card_id)
      CardSeason.where(card_id:).where.not(rarity: nil).joins(:season).where(catalog_seasons: { status: "published" })
        .order("catalog_seasons.number").pluck("catalog_seasons.number", :rarity)
        .map { |season_number, rarity| Edition.new(season_number:, rarity: rarity.to_sym) }
    end
  end
end
