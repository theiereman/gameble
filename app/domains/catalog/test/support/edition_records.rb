# Cards, their editions and their texts written straight, for the tests that arrange a catalog by hand.
module EditionRecords
  def card!(**attributes) = Catalog::Card.create!(**attributes)

  def edition!(**attributes) = Catalog::CardSeason.create!(**attributes)

  def set_release_date(card_id, date) = Catalog::Card.where(id: card_id).update_all(release_date: date)

  def unrate!(card_season_ids) = Catalog::CardSeason.where(id: card_season_ids).update_all(rarity: nil)

  def delete_card_texts(card_id, locale:) = Catalog::CardText.where(card_id:, locale:).delete_all

  def retitle_card(card_id, title) = Catalog::CardText.where(card_id:).update_all(title:)

  def unpublish_all_seasons! = Catalog::Season.update_all(status: "draft")
end
