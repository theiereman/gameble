require_relative "season_records"

# What the catalog tables hold, arranged and read for the tests of the web layer.
module CatalogRows
  include SeasonRecords

  def season_count = Catalog::Season.count
  def unpublish_seasons! = Catalog::Season.update_all(status: "draft", published_at: nil)
  def republish_season!(number, published_at:) = Catalog::Season.find_by!(number:).update!(published_at:)
  def season_events(season) = Rails.configuration.event_store.read.stream(Catalog::Season.stream_name(season.id)).to_a

  def create_card_season!(**attributes) = Catalog::CardSeason.create!(**attributes)
  def insert_card_season!(**attributes) = insert_card_seasons!([ attributes ]).sole

  # The same card in another season, with the figures of this edition of it.
  def insert_edition!(card_season_id, season_id:)
    one = Catalog::CardSeason.find(card_season_id)
    insert_card_season!(card_id: one.card_id, season_id:, prestige_score: one.prestige_score, rating: one.rating,
      rarity: one.rarity, number: one.number)
  end
  def update_card_seasons!(ids, **attributes) = Catalog::CardSeason.where(id: ids).update_all(attributes)
  def delete_card_seasons!(ids) = Catalog::CardSeason.where(id: ids).delete_all

  def update_season_cards!(season, **attributes)
    Catalog::Card.joins(:card_seasons).where(catalog_card_seasons: { season_id: season.id }).update_all(attributes)
  end

  def update_cards!(ids, **attributes) = Catalog::Card.where(id: ids).update_all(attributes)

  def insert_set_row!(**attributes) = Catalog::Set.insert_all!([ attributes ], returning: :id).rows.flatten.sole
  def insert_set_memberships!(rows) = Catalog::SetMembership.insert_all!(rows)
  def insert_set_requirements!(rows) = Catalog::SetTier.insert_all!(rows)
  def update_card_texts!(card_id, locale, **attributes) = Catalog::CardText.where(card_id:, locale:).update_all(attributes)

  # The cards of a season, in creation order.
  def season_card_records(season)
    Catalog::Card.joins(:card_seasons).where(catalog_card_seasons: { season_id: season.id }).order(:id).to_a
  end

  # The cards of these source keys, by source key.
  def cards_by_source_key(source_keys) = Catalog::Card.where(source_key: source_keys).index_by(&:source_key)
  def cards_from_source(prefix) = Catalog::Card.where("source_key LIKE ?", "#{prefix}%").order(:id).to_a

  def staged_cards(batch_token) = Catalog::StagedCardSeason.where(batch_token:).to_a
  def delete_staged_cards! = Catalog::StagedCardSeason.delete_all

  def theme_count = Catalog::Theme.count
  def theme_of_key(key) = Catalog::Theme.find_by!(key:)
  def classification_of_tag(tag_key) = Catalog::TagClassification.find_by(tag_key:)

  def share_image_count = Catalog::ShareImage.count

  def roadmap_milestone_count = Catalog::RoadmapMilestone.count
  def roadmap_milestone_wordings = Catalog::RoadmapMilestone.order(:position).pluck(:wording_en)
  def roadmap_story_wordings = Catalog::RoadmapStory.pluck(:wording_en)
  def roadmap_digests = digests_of(Catalog::RoadmapMilestone, Catalog::RoadmapStory)
  def publication_digests = digests_of(Catalog::Season, Catalog::CardSeason, Catalog::Set, Catalog::SetMembership)
  def theme_digests = digests_of(Catalog::Theme, Catalog::TagClassification)

  def smallest_franchise_set = Catalog::SetBuilder::MIN_GAMES
  def studio_set_review_floor = Catalog::SetBuilder::STUDIO_REVIEW_FLOOR

  private

  # One digest per row of each table, to tell that nothing was written.
  def digests_of(*models) = models.map { |model| model.order(:id).pluck(Arel.sql("md5(#{model.table_name}::text)")) }
end
