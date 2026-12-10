require_relative "row_digests"

# Seasons written straight, for the tests that need one besides the fixtures'.
module SeasonRecords
  include RowDigests

  def next_season_number = Catalog::Season.next_number
  def draft_season!(number: next_season_number) = Catalog::Season.create!(status: :draft, number:)

  def published_season!(number: next_season_number, published_at: Time.current)
    Catalog::Season.create!(status: :published, number:, published_at:)
  end

  # Published seasons of these numbers; their ids, in the order given.
  def published_seasons!(numbers, published_at: Time.current)
    Catalog::Season.insert_all!(numbers.map { { status: :published, number: it, published_at: } }, returning: :id).rows.flatten
  end

  def delete_draft_seasons!
    Catalog::CardSeason.where(season_id: Catalog::Season.draft.select(:id)).delete_all
    Catalog::Season.draft.delete_all
  end

  def unpublish_seasons! = Catalog::Season.update_all(status: "draft", published_at: nil)
  def republish_season!(number, published_at:) = Catalog::Season.find_by!(number:).update!(published_at:)
  def season_events(season) = Rails.configuration.event_store.read.stream(Catalog::Season.stream_name(season.id)).to_a

  def season_count = Catalog::Season.count

  def publication_digests = digests_of(Catalog::Season, Catalog::CardSeason, Catalog::Set, Catalog::SetMembership)
end
