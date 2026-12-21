module Catalog
  module CardSearch
    LIMIT = 3
    MIN_QUERY = 2
    MAX_QUERY = 100
    MIN_APPROXIMATE_QUERY = 4
    CLOSENESS = 0.6

    Match = Data.define(:slug, :season_number, :title, :year)

    def self.call(query:, locale:, excluding_card_ids: [])
      key = SearchKey.of(query.to_s.first(MAX_QUERY))
      return [] if key.length < MIN_QUERY

      CardSeason.where(id: latest_editions(key, locale, excluding_card_ids))
        .joins(:card, :season)
        .joins("JOIN catalog_card_texts ON catalog_card_texts.card_id = catalog_card_seasons.card_id AND catalog_card_texts.locale = #{CardSeason.connection.quote(locale.to_s)}")
        .order(title_rank(key), closeness(key).desc, Arel.sql("catalog_card_texts.title"), "catalog_card_seasons.card_id")
        .limit(LIMIT)
        .pluck("catalog_cards.slug", "catalog_seasons.number", "catalog_card_texts.title", "catalog_cards.release_date")
        .map { |slug, number, title, released| Match.new(slug:, season_number: number, title:, year: released.year) }
    end

    def self.title_rank(key)
      Arel.sql(CardSeason.sanitize_sql_array([
        "CASE WHEN catalog_card_texts.title_key = ? THEN 0 WHEN catalog_card_texts.title_key LIKE ? THEN 1 " \
        "WHEN catalog_card_texts.title_key LIKE ? THEN 2 ELSE 3 END", key, "#{key}%", "%#{key}%"
      ]))
    end
    private_class_method :title_rank

    def self.closeness(key)
      Arel.sql(CardSeason.sanitize_sql_array([ "word_similarity(?, catalog_card_texts.title_key)", key ]))
    end
    private_class_method :closeness

    def self.named_or_close(key, locale)
      texts = CardText.in_locale(locale)
      return texts.naming(key) if key.length < MIN_APPROXIMATE_QUERY

      texts.naming(key).or(texts.where("word_similarity(?, title_key) >= ?", key, CLOSENESS))
    end
    private_class_method :named_or_close

    def self.latest_editions(key, locale, excluded)
      editions = CardSeason.where.not(rarity: nil).of_published_seasons
        .where(card_id: named_or_close(key, locale).select(:card_id))
      editions = editions.where.not(card_id: excluded) if excluded.any?
      editions.order(Arel.sql("catalog_card_seasons.card_id, catalog_seasons.number DESC"))
        .select(Arel.sql("DISTINCT ON (catalog_card_seasons.card_id) catalog_card_seasons.id"))
    end
    private_class_method :latest_editions
  end
end
