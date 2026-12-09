require "test_helper"

class Catalog::RelationsTest < ActiveSupport::TestCase
  test "card seasons expose their identity columns and filter by card, season and rarity" do
    portal = catalog_card_seasons(:portal_one)

    facts = Catalog::CardSeason.facts.of_cards(portal.card_id).of_season(portal.season_id).rated.to_a

    assert_equal [ portal.id ], facts.map(&:id)
    assert_equal %w[id card_id season_id rarity number], Catalog::CardSeason.facts.to_a.first.attributes.keys
  end

  test "rated leaves out the card seasons without a rarity" do
    unrated = Catalog::CardSeason.create!(card: catalog_cards(:portal), season: Catalog::Season.create!(number: 9), prestige_score: 0.5, rating: 90)

    assert_includes Catalog::CardSeason.all, unrated
    assert_not_includes Catalog::CardSeason.rated, unrated
  end

  test "set relations expose their columns and filter by season" do
    set = Catalog::Set.first

    assert_equal %w[id season_id kind key], Catalog::Set.facts.first.attributes.keys
    assert_equal [ set.season_id ], Catalog::Set.of_season(set.season_id).distinct.pluck(:season_id)
    assert_equal %w[id set_id card_season_id position], Catalog::SetMembership.facts.first.attributes.keys
    assert_equal %w[set_id tier required], Catalog::SetTier.facts.first.attributes.keys - %w[id]
  end

  test "card texts expose their columns and filter by locale" do
    assert_equal %w[card_id locale title], Catalog::CardText.facts.first.attributes.keys - %w[id]
    assert_equal [ "fr" ], Catalog::CardText.in_locale(:fr).distinct.pluck(:locale)
  end
end
