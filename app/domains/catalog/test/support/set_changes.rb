# Changes to the sets of a season that publication would not make.
module SetChanges
  # Their ids, in the order given.
  def insert_sets!(rows) = Catalog::Set.insert_all!(rows, returning: :id).rows.flatten

  def append_set_members(set_id, card_season_ids, from:)
    Catalog::SetMembership.insert_all!(card_season_ids.each_with_index.map { |card_season_id, index| { set_id:, card_season_id:, position: index + from } })
  end

  def require_cards_for_tier(set_id, tier, required) = Catalog::SetTier.where(set_id:, tier: tier.to_s).update_all(required:)

  def rekey_sets(season, key, params) = Catalog::Set.where(season_id: season.id).update_all(key:, params:)

  # The id of a set of the season, created if the season has none.
  def any_set_id(season)
    (Catalog::Set.where(season_id: season.id).first || Catalog::Set.create!(season_id: season.id, kind: "theme", key: "old", params: { "theme" => "old" })).id
  end

  # Removes a season committed for real, with its set and card editions.
  def delete_season_and_set!(season_id:, set_id:)
    Catalog::SetMembership.where(set_id:).delete_all
    Catalog::SetTier.where(set_id:).delete_all
    Catalog::Set.where(id: set_id).delete_all
    Catalog::CardSeason.where(season_id:).delete_all
    Catalog::Season.where(id: season_id).delete_all
  end
end
