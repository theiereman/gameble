# Seasons written straight, for the tests that need one besides the fixtures'.
module SeasonRecords
  def next_season_number = Catalog::Season.next_number

  def draft_season!(number: next_season_number) = Catalog::Season.create!(status: :draft, number:)

  def published_season!(number: next_season_number, published_at: Time.current)
    Catalog::Season.create!(status: :published, number:, published_at:)
  end

  # Published seasons of these numbers; their ids, in the order given.
  def published_seasons!(numbers, published_at: Time.current)
    Catalog::Season.insert_all!(numbers.map { { status: :published, number: it, published_at: } }, returning: :id).rows.flatten
  end

  # Card-season rows written as given; their ids, in the order given.
  def insert_card_seasons!(rows) = Catalog::CardSeason.insert_all!(rows, returning: :id).rows.flatten

  # Published seasons of these numbers; their ids, in the order given.
  def published_seasons!(numbers, published_at: Time.current)
    Catalog::Season.insert_all!(numbers.map { { status: :published, number: it, published_at: } }, returning: :id).rows.flatten
  end

  # Card-season rows written as given; their ids, in the order given.
  def insert_card_seasons!(rows) = Catalog::CardSeason.insert_all!(rows, returning: :id).rows.flatten
end
