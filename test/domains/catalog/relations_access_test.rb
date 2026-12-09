require "test_helper"

class Catalog::RelationsAccessTest < ActiveSupport::TestCase
  test "each relation lists the rows of its table" do
    expected = {
      cards: "catalog_cards", card_texts: "catalog_card_texts", card_seasons: "catalog_card_seasons", seasons: "catalog_seasons",
      sets: "catalog_sets", set_memberships: "catalog_set_memberships", set_tiers: "catalog_set_tiers"
    }

    expected.each do |name, table|
      relation = Catalog::Relations.public_send(name)

      assert_equal table, relation.table_name
      assert_equal ApplicationRecord.connection.select_value("SELECT COUNT(*) FROM #{table}"), relation.count
    end
  end

  test "the relations keep the scopes of their model" do
    assert_includes Catalog::Relations.card_seasons.rated.to_sql, "rarity"
    assert_not_empty Catalog::Relations.sets.facts.to_a
  end

  test "the tier and key names are published by the values" do
    assert_equal Catalog::TierTable::METALS + Catalog::TierTable::RANKS + [ Catalog::TierTable::COMPLETE ], Catalog::TierTable::ALL
    assert_match Catalog::SetKind::KEY_FORMAT, "some-key_1"
  end
end
