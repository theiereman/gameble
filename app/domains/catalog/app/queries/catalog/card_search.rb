module Catalog
  module CardSearch
    LIMIT = 6
    MIN_QUERY = 2
    MAX_QUERY = 100

    Match = Data.define(:slug, :season_number, :title, :year)

    def self.call(query:, locale:, excluding_card_ids: [])
      text = query.to_s.strip.first(MAX_QUERY)
      return [] if text.length < MIN_QUERY

      CardSeason.where(id: latest_editions(text, locale, excluding_card_ids))
        .joins(:card, :season)
        .joins("JOIN catalog_card_texts ON catalog_card_texts.card_id = catalog_card_seasons.card_id AND catalog_card_texts.locale = #{CardSeason.connection.quote(locale.to_s)}")
        .order(title_rank(text), Arel.sql("catalog_card_texts.title"), "catalog_card_seasons.card_id")
        .limit(LIMIT)
        .pluck("catalog_cards.slug", "catalog_seasons.number", "catalog_card_texts.title", "catalog_cards.release_date")
        .map { |slug, number, title, released| Match.new(slug:, season_number: number, title:, year: released.year) }
    end

    def self.title_rank(text)
      like = CardSeason.sanitize_sql_like(text)
      Arel.sql(CardSeason.sanitize_sql_array([
        "CASE WHEN catalog_card_texts.title ILIKE ? THEN 0 WHEN catalog_card_texts.title ILIKE ? THEN 1 ELSE 2 END", like, "#{like}%"
      ]))
    end
    private_class_method :title_rank

    def self.latest_editions(text, locale, excluded)
      pattern = "%#{CardSeason.sanitize_sql_like(text)}%"
      editions = CardSeason.where.not(rarity: nil).of_published_seasons
        .where(card_id: CardText.in_locale(locale).where("title ILIKE ?", pattern).select(:card_id))
      editions = editions.where.not(card_id: excluded) if excluded.any?
      editions.order(Arel.sql("catalog_card_seasons.card_id, catalog_seasons.number DESC"))
        .select(Arel.sql("DISTINCT ON (catalog_card_seasons.card_id) catalog_card_seasons.id"))
    end
    private_class_method :latest_editions
  end
end
