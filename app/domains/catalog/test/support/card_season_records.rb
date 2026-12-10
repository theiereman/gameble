# Card-seasons and what publication gives them, written and read straight.
module CardSeasonRecords
  def card_season_ids(season_id) = Catalog::CardSeason.where(season_id:).ids
  def card_season_count(season_id: nil) = card_seasons_in(season_id).count
  def card_season_values(*columns, season_id: nil) = card_seasons_in(season_id).order(:id).pluck(*columns)
  def clear_review_counts! = Catalog::CardSeason.update_all(review_count: nil)
  def card_season_for(season_id, card_id) = Catalog::CardSeason.find_by!(season_id:, card_id:)
  def sole_card_season_of(season_id) = Catalog::CardSeason.find_by!(season_id:)

  def save_card_season_unvalidated!(**attributes) = Catalog::CardSeason.new(**attributes).save!(validate: false)

  def delete_draft_seasons!
    Catalog::CardSeason.where(season_id: Catalog::Season.draft.select(:id)).delete_all
    Catalog::Season.draft.delete_all
  end

  def season_count = Catalog::Season.count

  def rarities_by_source_key(season_id)
    Catalog::CardSeason.where(season_id:).joins(:card).pluck("catalog_cards.source_key", :rarity).to_h
  end

  def set_kinds_and_keys_of(card_season_id)
    Catalog::SetMembership.where(card_season_id:).joins(:set).pluck("catalog_sets.kind", "catalog_sets.key")
  end

  def set_count(season_id:, kind:) = Catalog::Set.where(season_id:, kind:).count

  # { set key => the source keys of its cards, sorted }
  def set_source_keys(season_id)
    Catalog::Set.where(season_id:).includes(memberships: { card_season: :card })
      .to_h { |set| [ set.key, set.memberships.map { |membership| membership.card_season.card.source_key }.sort ] }
  end

  # { main theme => the source keys of its cards, sorted }
  def main_theme_source_keys(season_id)
    Catalog::CardSeason.where(season_id:).where.not(main_theme: nil).joins(:card)
      .pluck(:main_theme, "catalog_cards.source_key").group_by(&:first).transform_values { |pairs| pairs.map(&:last).sort }
  end

  private

  def card_seasons_in(season_id) = season_id ? Catalog::CardSeason.where(season_id:) : Catalog::CardSeason.all
end
