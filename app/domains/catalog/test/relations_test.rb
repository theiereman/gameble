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

    assert_equal %w[id season_id kind key params], Catalog::Set.facts.first.attributes.keys
    assert_equal [ set.season_id ], Catalog::Set.of_season(set.season_id).distinct.pluck(:season_id)
    assert_equal %w[id set_id card_season_id position], Catalog::SetMembership.facts.first.attributes.keys
    assert_equal %w[set_id tier required], Catalog::SetTier.facts.first.attributes.keys - %w[id]
  end

  test "card texts expose their columns and filter by locale" do
    assert_equal %w[card_id locale title], Catalog::CardText.facts.first.attributes.keys - %w[id]
    assert_equal [ "fr" ], Catalog::CardText.in_locale(:fr).distinct.pluck(:locale)
  end

  test "published seasons, season facts and tier thresholds narrow their rows" do
    portal = catalog_card_seasons(:portal_one)
    draft = Catalog::CardSeason.create!(card: portal.card, season: Catalog::Season.create!(number: 8), prestige_score: 0.5, rating: 90)

    assert_includes Catalog::CardSeason.of_published_seasons, portal
    assert_not_includes Catalog::CardSeason.of_published_seasons, draft
    assert_equal %w[id number status], Catalog::Season.facts.first.attributes.keys
    assert_equal [ "complete" ], Catalog::SetTier.of_sets(Catalog::SetTier.pluck(:set_id)).where(tier: "complete").distinct.pluck(:tier)
    assert_not_includes Catalog::SetTier.thresholds.pluck(:tier), "complete"
  end

  test "card seasons are left-joined to another query by their card" do
    portal = catalog_card_seasons(:portal_one)
    held = "SELECT #{portal.card_id} AS card_id, 7 AS copies"

    joined = Catalog::CardSeason.of_cards(portal.card_id).left_joined_by_card(held, as: "held").pluck("held.copies")

    assert_equal [ 7 ] * Catalog::CardSeason.of_cards(portal.card_id).count, joined
  end

  test "card seasons are found by the slug or the season number of their card and season" do
    portal = catalog_card_seasons(:portal_one)

    found = Catalog::CardSeason.select(:id).with_slug.with_season_number.of_slugs([ "portal" ]).of_season_numbers([ portal.season.number ]).to_a

    assert_equal [ [ portal.id, "portal", portal.season.number ] ], found.map { [ it.id, it.slug, it.season_number ] }
    assert_equal %w[id slug release_date], Catalog::Card.facts.first.attributes.keys
  end

  test "card seasons match a text in a locale or a publisher" do
    text = Catalog::CardText.first
    card = text.card

    by_title = Catalog::CardSeason.matching_text(text.locale, "%#{text.title}%")
    by_publisher = Catalog::CardSeason.matching_text("en", "%#{card.publisher}%") if card.publisher.present?

    assert_includes by_title.pluck(:card_id), card.id
    assert_includes by_publisher.pluck(:card_id), card.id if by_publisher
    assert_empty Catalog::CardSeason.matching_text("en", "%no-such-text-anywhere%")
  end
end
