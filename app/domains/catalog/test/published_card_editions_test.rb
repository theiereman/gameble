require "test_helper"

class Catalog::PublishedCardEditionsTest < ActiveSupport::TestCase
  test "a card's editions come with their rarity, the oldest season first, a draft season left out" do
    card = catalog_cards(:rare_card)
    second = Catalog::Season.create!(number: 2)
    Catalog::CardSeason.create!(card:, season: second, prestige_score: 0.9, rating: 90, rarity: :epic, number: 1)
    second.update!(status: :published, published_at: Time.current)
    Catalog::CardSeason.create!(card:, season: Catalog::Season.create!(number: 3), prestige_score: 0.9, rating: 90, rarity: :legendary, number: 1)

    editions = Catalog::PublishedCardEditions.call(card.id)

    assert_equal [ [ 1, :rare ], [ 2, :epic ] ], editions.map { [ it.season_number, it.rarity ] }
  end
end
