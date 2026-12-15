# Cards, their texts and their art, written and read straight.
module CatalogCards
  IMPORTED_CARDS = "source_key LIKE 'steam:%'"

  def card_by_source_key(source_key) = Catalog::Card.find_by!(source_key:)
  def card_with_source_key?(source_key) = Catalog::Card.exists?(source_key:)
  def first_card_id = Catalog::Card.first.id
  def card_count = Catalog::Card.count
  def card_text_count = Catalog::CardText.count
  def imported_card_count = Catalog::Card.where(IMPORTED_CARDS).count
  def imported_card_values(*columns) = Catalog::Card.where(IMPORTED_CARDS).order(:source_key).pluck(*columns)
  def imported_card_titles(locale) = Catalog::CardText.where(locale:, card: Catalog::Card.where(IMPORTED_CARDS)).pluck(:title)
  def clear_imported_card_credits! = Catalog::Card.where(IMPORTED_CARDS).update_all(developers: [], franchises: [])
  def card_values(*columns) = Catalog::Card.order(:id).pluck(*columns)
  def source_key_of(card_id) = Catalog::Card.find(card_id).source_key

  # Gives the season's cards, in card order, these tag lists.
  def tag_season_cards(season_id, tag_lists)
    cards = Catalog::Card.joins(:card_seasons).where(catalog_card_seasons: { season_id: }).order(:id)
    cards.zip(tag_lists).each { |card, tags| card.update_columns(tags:) }
  end

  def card!(**attributes) = Catalog::Card.create!(**attributes)

  # A card with a title in each locale and one common edition in the season; the edition's id.
  def game_in_season!(season_id:, slug:, title:, french_title: title, release_year: 2020)
    card = card!(source_key: "src:#{slug}", slug:, release_date: Date.new(release_year, 1, 1), image_url: "https://images.example.test/#{slug}.jpg",
      store_url: "https://store.example.test/#{slug}")
    Catalog::CardText.insert_all!([ { card_id: card.id, locale: "en", title: }, { card_id: card.id, locale: "fr", title: french_title } ])
    number = (Catalog::CardSeason.where(season_id:).maximum(:number) || 0) + 1
    insert_card_season!(card_id: card.id, season_id:, prestige_score: 0.2, rating: 80.0, rarity: 1, number:)
  end
  def set_release_date(card_id, date) = Catalog::Card.where(id: card_id).update_all(release_date: date)
  def delete_card_texts(card_id, locale:) = Catalog::CardText.where(card_id:, locale:).delete_all

  def set_card_art(card_season_id, url)
    Catalog::Card.joins(:card_seasons).where(catalog_card_seasons: { id: card_season_id }).update_all(image_url: url)
  end

  # The cards of a season, in creation order.
  def season_card_records(season)
    Catalog::Card.joins(:card_seasons).where(catalog_card_seasons: { season_id: season.id }).order(:id).to_a
  end

  # The cards of these source keys, by source key.
  def cards_by_source_key(source_keys) = Catalog::Card.where(source_key: source_keys).index_by(&:source_key)
  def cards_from_source(prefix) = Catalog::Card.where("source_key LIKE ?", "#{prefix}%").order(:id).to_a

  def retitle_card(card_id, title, locale: nil) = Catalog::CardText.where({ card_id:, locale: }.compact).update_all(title:)

  def set_card_genres(source_keys, genres) = Catalog::Card.where(source_key: source_keys).update_all(genres:)
  def rename_card_source_key(from, to) = Catalog::Card.where(source_key: from).update_all(source_key: to)
  def set_card_publisher(card_id, publisher) = Catalog::Card.where(id: card_id).update_all(publisher:)

  # Gives every card of the season these tags.
  def retag_season(season, tags)
    Catalog::Card.joins(:card_seasons).where(catalog_card_seasons: { season_id: season.id }).update_all(tags:)
  end
end
