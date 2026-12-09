module Catalog
  module PublishedCardCovers
    Cover = Data.define(:card_id, :source_key)

    def self.call(after_id:, limit:)
      published = CardSeason.where.not(rarity: nil).joins(:season).where(catalog_seasons: { status: "published" }).select(:card_id)
      Card.where(id: published).where("catalog_cards.id > ?", after_id).order(:id).limit(limit)
        .pluck(:id, :source_key).map { |id, source_key| Cover.new(card_id: id, source_key:) }
    end
  end
end
