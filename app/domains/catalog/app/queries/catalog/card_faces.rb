module Catalog
  # What a duel shows of a game whatever its edition: its title in the locale and its cover.
  module CardFaces
    Face = Data.define(:card_id, :slug, :title, :image_url)

    def self.call(card_ids, locale:)
      ids = card_ids.compact.uniq
      return {} if ids.empty?

      Card.where(id: ids).joins("JOIN catalog_card_texts ON catalog_card_texts.card_id = catalog_cards.id")
        .where(catalog_card_texts: { locale: locale.to_s })
        .pluck("catalog_cards.id", "catalog_cards.slug", "catalog_card_texts.title", "catalog_cards.image_url")
        .to_h { |id, slug, title, image_url| [ id, Face.new(card_id: id, slug:, title:, image_url:) ] }
    end
  end
end
