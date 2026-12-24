require_relative "catalog_seeds"

# The sets of a season: built straight into the catalog with their members
# and the tiers they ask, changed as publication would not, and read.
module CatalogSets
  include CatalogSeeds

  # A set holding `members` (card-season ids), asking `tiers` ({ tier => required }); its id.
  def insert_set(members, tiers, kind: "theme", key: "roguelike", params: { kind => key }, season: catalog_seasons(:one))
    set_id = Catalog::Set.insert_all!([ { season_id: season.id, kind:, key:, params: } ], returning: :id).rows.flatten.sole
    Catalog::SetMembership.insert_all!(members.each_with_index.map { |id, index| { set_id:, card_season_id: id, position: index + 1 } }) if members.any?
    Catalog::SetTier.insert_all!(tiers.map { |tier, required| { set_id:, tier: tier.to_s, required: } }) if tiers.any?
    set_id
  end

  # Four themes of five cards the fixture season's common card reaches at
  # once, the Metroidvania highest (gold); their ids, Metroidvania last.
  def insert_four_themes
    members = [ catalog_card_seasons(:common_card_one).id, catalog_card_seasons(:rare_card_one).id, *unheld_cards(3) ]
    %w[roguelike horror cosy].map { insert_set(members, { bronze: 1, complete: 5 }, key: it) } +
      [ insert_set(members, { bronze: 1, silver: 1, gold: 1, complete: 5 }, key: "metroidvania") ]
  end

  # `count` new cards of the fixture season no player holds, to bring a set
  # up to a size with tiers; their card-season ids.
  def unheld_cards(count)
    prefix = "unheld-#{SecureRandom.hex(4)}"
    season = seed_card_seasons(Array.new(count) { 0.1 + (it * 0.001) }, season: catalog_seasons(:one), prefix:)
    cards = Catalog::CardSeason.where(season_id: season.id, card_id: Catalog::Card.where("slug LIKE ?", "#{prefix}-%").select(:id))
    rate(cards, Catalog::Rarity::TIERS.keys.first)
    cards.order(:id).ids
  end

  # A new published season (the next number) of `count` common cards,
  # reviewed `review_counts` times in card order (nil: unreviewed), seeded
  # with CatalogSeeds; the season and its card-season ids in card order.
  def published_cards(count, review_counts: Array.new(count))
    season = seed_card_seasons(Array.new(count) { |index| (count - index).to_f }, review_counts:, prefix: "board")
    rate(Catalog::CardSeason.where(season_id: season.id), Catalog::Rarity::TIERS.keys.first)
    season.update!(status: :published, published_at: Time.current)
    [ season, Catalog::CardSeason.where(season_id: season.id).order(:id).ids ]
  end

  # A theme of `season` holding `members`, tiered as an earlier season
  # tiered a theme of their number (bronze, silver and gold at 10, 25 and
  # 50 % rounded up); its id.
  def insert_theme(members, key:, season:)
    insert_set(members, metal_tiers(members.size), kind: "theme", key:, params: { "theme" => key }, season:)
  end

  # A theme of `season` holding `members`, tiered as publication tiers a set
  # of their number now (Catalog::TierTable); its id.
  def insert_ranked_theme(members, key:, season:)
    insert_set(members, Catalog::TierTable.tiers(members.size), kind: "theme", key:, params: { "theme" => key }, season:)
  end

  def metal_tiers(count)
    { "bronze" => 10, "silver" => 25, "gold" => 50 }.transform_values { |percent| (count * percent).ceildiv(100) }.merge("complete" => count)
  end

  # A published season numbered `number` over the fixtures' five card-seasons,
  # with one roguelike theme of four tiers; the season, its card-season ids
  # (common to legendary) and the set's id.
  def publish_fixture_season_copy(number:)
    season = Catalog::Season.create!(status: :published, number:, published_at: Time.current)
    rows = %i[common_card_one uncommon_card_one rare_card_one portal_one legendary_card_one].map do |name|
      one = catalog_card_seasons(name)
      { card_id: one.card_id, season_id: season.id, prestige_score: one.prestige_score, rating: one.rating, rarity: one.rarity, number: one.number }
    end
    cards = Catalog::CardSeason.insert_all!(rows, returning: :id).rows.flatten
    set_id = insert_set(cards, { novice: 1, apprentice: 2, adept: 3, complete: 5 }, season:)
    [ season, cards, set_id ]
  end

  # The card-season ids of the set `key` of `season`, in slot order.
  def set_members(season, key)
    set = Catalog::Set.find_by!(season_id: season.id, key:)
    Catalog::SetMembership.where(set_id: set.id).order(:position, :id).pluck(:card_season_id)
  end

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

  def set_kinds_and_keys_of(card_season_id)
    Catalog::SetMembership.where(card_season_id:).joins(:set).pluck("catalog_sets.kind", "catalog_sets.key")
  end

  def set_count(season_id:, kind:) = Catalog::Set.where(season_id:, kind:).count

  # { set key => the source keys of its cards, sorted }
  def give_source_key(card_season_id, source_key)
    Catalog::Card.where(id: Catalog::CardSeason.where(id: card_season_id).select(:card_id)).update_all(source_key:)
  end

  def set_source_keys(season_id)
    Catalog::Set.where(season_id:).includes(memberships: { card_season: :card })
      .to_h { |set| [ set.key, set.memberships.map { |membership| membership.card_season.card.source_key }.sort ] }
  end

  # { main theme => the source keys of its cards, sorted }
  def main_theme_source_keys(season_id)
    Catalog::CardSeason.where(season_id:).where.not(main_theme: nil).joins(:card)
      .pluck(:main_theme, "catalog_cards.source_key").group_by(&:first).transform_values { |pairs| pairs.map(&:last).sort }
  end

  def insert_set_row!(**attributes) = Catalog::Set.insert_all!([ attributes ], returning: :id).rows.flatten.sole
  def insert_set_memberships!(rows) = Catalog::SetMembership.insert_all!(rows)
  def insert_set_requirements!(rows) = Catalog::SetTier.insert_all!(rows)
  def smallest_franchise_set = Catalog::SetBuilder::MIN_GAMES
  def studio_set_review_floor = Catalog::SetBuilder::STUDIO_REVIEW_FLOOR
  def unsaved_set(**attributes) = Catalog::Set.new(**attributes)
  def complete_tier = Catalog::SetTier::COMPLETE
end
