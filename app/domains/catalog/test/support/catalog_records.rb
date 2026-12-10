# Cards, their texts, sets and share images, written and read straight.
module CatalogRecords
  IMPORTED_CARDS = "source_key LIKE 'steam:%'"

  def card_by_source_key(source_key) = Catalog::Card.find_by!(source_key:)
  def card_with_source_key?(source_key) = Catalog::Card.exists?(source_key:)
  def first_card_id = Catalog::Card.first.id
  def card_count = Catalog::Card.count
  def card_text_count = Catalog::CardText.count
  def create_catalog_card!(**attributes) = Catalog::Card.create!(**attributes)

  def imported_card_count = Catalog::Card.where(IMPORTED_CARDS).count
  def imported_card_values(*columns) = Catalog::Card.where(IMPORTED_CARDS).order(:source_key).pluck(*columns)
  def imported_card_titles(locale) = Catalog::CardText.where(locale:, card: Catalog::Card.where(IMPORTED_CARDS)).pluck(:title)
  def clear_imported_card_credits! = Catalog::Card.where(IMPORTED_CARDS).update_all(developers: [], franchises: [])
  def update_cards!(source_keys, **attributes) = Catalog::Card.where(source_key: source_keys).update_all(attributes)
  def card_values(*columns) = Catalog::Card.order(:id).pluck(*columns)
  def source_key_of(card_id) = Catalog::Card.find(card_id).source_key

  # Gives the season's cards, in card order, these tag lists.
  def tag_season_cards(season_id, tag_lists)
    cards = Catalog::Card.joins(:card_seasons).where(catalog_card_seasons: { season_id: }).order(:id)
    cards.zip(tag_lists).each { |card, tags| card.update_columns(tags:) }
  end

  def retitle_card(card, locale, title) = Catalog::CardText.where(card:, locale:).update_all(title:)

  def unsaved_set(**attributes) = Catalog::Set.new(**attributes)
  def complete_tier = Catalog::SetTier::COMPLETE

  def share_image_count = Catalog::ShareImage.count
  def share_image_of(card_season_id, locale) = Catalog::ShareImage.find_by!(card_season_id:, locale:)
end
