# Card-seasons, the editions of cards, written and read straight.
module CardSeasons
  def card_season_ids(season_id) = Catalog::CardSeason.where(season_id:).ids
  def card_season_count(season_id: nil) = card_seasons_in(season_id).count
  def card_season_values(*columns, season_id: nil) = card_seasons_in(season_id).order(:id).pluck(*columns)
  def clear_review_counts! = Catalog::CardSeason.update_all(review_count: nil)
  def card_season_for(season_id, card_id) = Catalog::CardSeason.find_by!(season_id:, card_id:)
  def sole_card_season_of(season_id) = Catalog::CardSeason.find_by!(season_id:)
  def save_card_season_unvalidated!(**attributes) = Catalog::CardSeason.new(**attributes).save!(validate: false)

  def rarities_by_source_key(season_id)
    Catalog::CardSeason.where(season_id:).joins(:card).pluck("catalog_cards.source_key", :rarity).to_h
  end

  # Card-season rows written as given; their ids, in the order given.
  def insert_card_seasons!(rows) = Catalog::CardSeason.insert_all!(rows, returning: :id).rows.flatten
  def edition!(**attributes) = Catalog::CardSeason.create!(**attributes)
  def unrate!(card_season_ids) = Catalog::CardSeason.where(id: card_season_ids).update_all(rarity: nil)
  def insert_card_season!(**attributes) = insert_card_seasons!([ attributes ]).sole

  # The same card in another season, with the figures of this edition of it.
  def insert_edition!(card_season_id, season_id:)
    one = Catalog::CardSeason.find(card_season_id)
    insert_card_season!(card_id: one.card_id, season_id:, prestige_score: one.prestige_score, rating: one.rating,
      rarity: one.rarity, number: one.number)
  end

  def delete_card_seasons!(ids) = Catalog::CardSeason.where(id: ids).delete_all

  def set_main_theme(card_season_ids, main_theme) = Catalog::CardSeason.where(id: card_season_ids).update_all(main_theme:)

  def set_review_figures(card_season_ids, review_count:, rating:)
    Catalog::CardSeason.where(id: card_season_ids).update_all(review_count:, rating:)
  end

  def set_prestige_score_version(card_season_ids, version)
    Catalog::CardSeason.where(id: card_season_ids).update_all(prestige_score_version: version)
  end

  private

  def card_seasons_in(season_id) = season_id ? Catalog::CardSeason.where(season_id:) : Catalog::CardSeason.all
end
