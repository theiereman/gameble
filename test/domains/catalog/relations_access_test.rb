require "test_helper"

class Catalog::RelationsAccessTest < ActiveSupport::TestCase
  test "each relation lists the rows of its table" do
    assert_equal Catalog::Card.count, Catalog::Relations.cards.count
    assert_equal Catalog::CardSeason.count, Catalog::Relations.card_seasons.count
    assert_equal Catalog::Season.count, Catalog::Relations.seasons.count
    assert_equal Catalog::Set.count, Catalog::Relations.sets.count
    assert_equal Catalog::SetMembership.count, Catalog::Relations.set_memberships.count
    assert_equal Catalog::SetTier.count, Catalog::Relations.set_tiers.count
    assert_equal Catalog::CardText.count, Catalog::Relations.card_texts.count
  end

  test "the relations keep the scopes of their model" do
    assert_equal Catalog::CardSeason.rated.to_sql, Catalog::Relations.card_seasons.rated.to_sql
    assert_equal Catalog::Set.table_name, Catalog::Relations.sets.table_name
  end

  test "the tier names are published by the tier table" do
    assert_equal Catalog::SetTier::TIERS, Catalog::TierTable::ALL
    assert_equal Catalog::SetTier::COMPLETE, Catalog::TierTable::COMPLETE
    assert_equal Catalog::Set::KEY_FORMAT, Catalog::SetKind::KEY_FORMAT
  end
end
