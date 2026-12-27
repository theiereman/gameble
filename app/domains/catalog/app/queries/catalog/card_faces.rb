module Catalog
  # What a duel shows of a game: its title in the locale, its cover, and what its latest published edition prints on it.
  module CardFaces
    Face = Data.define(:card_id, :slug, :title, :image_url, :publisher, :year, :genre, :number) do
      def initialize(publisher: nil, year: nil, genre: nil, number: nil, **) = super

      def number_label = number && CardNumber.label(number)
    end

    def self.call(card_ids, locale:)
      ids = card_ids.compact.uniq
      return {} if ids.empty?

      printed = printed_on(ids)
      Card.where(id: ids).joins("JOIN catalog_card_texts ON catalog_card_texts.card_id = catalog_cards.id")
        .where(catalog_card_texts: { locale: locale.to_s })
        .pluck("catalog_cards.id", "catalog_cards.slug", "catalog_card_texts.title", "catalog_cards.image_url", "catalog_cards.publisher", "catalog_cards.release_date")
        .to_h do |id, slug, title, image_url, publisher, release_date|
          genre, number = printed[id]
          [ id, Face.new(card_id: id, slug:, title:, image_url:, publisher:, year: release_date&.year, genre:, number:) ]
        end
    end

    def self.printed_on(card_ids)
      CardSeason.where(id: LatestPublishedCardSeasons.call(card_ids).values).pluck(:card_id, :main_theme, :number)
        .to_h { |card_id, genre, number| [ card_id, [ genre, number ] ] }
    end
    private_class_method :printed_on
  end
end
