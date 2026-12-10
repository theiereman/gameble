# What an import run has staged and not promoted yet.
module StagedCardRecords
  def staged_row(batch_token, card_id) = Catalog::StagedCardSeason.find_by!(batch_token:, card_id:)
  def staged_row_count(batch_token) = Catalog::StagedCardSeason.where(batch_token:).count
  def sole_staged_card(batch_token) = Catalog::StagedCardSeason.where(batch_token:).sole.card

  def staged_scores_by_source_key(batch_token)
    Catalog::StagedCardSeason.where(batch_token:).joins(:card).order("catalog_cards.source_key")
      .pluck("catalog_cards.source_key", :prestige_score).to_h
  end

  def staged_event_count(batch_token)
    Rails.configuration.event_store.read.stream(Catalog::StagedCardSeason.stream_name(batch_token)).of_type(Catalog::CardSeasonStaged).count
  end

  def staged_cards(batch_token) = Catalog::StagedCardSeason.where(batch_token:).to_a
  def delete_staged_cards! = Catalog::StagedCardSeason.delete_all
end
