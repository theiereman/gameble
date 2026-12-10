require "test_helper"

class Catalog::FactReadersTest < ActiveSupport::TestCase
  READERS = {
    Catalog::CardFacts => "catalog_cards", Catalog::CardTextFacts => "catalog_card_texts", Catalog::CardSeasonFacts => "catalog_card_seasons",
    Catalog::SeasonFacts => "catalog_seasons", Catalog::SetFacts => "catalog_sets", Catalog::SetMembershipFacts => "catalog_set_memberships",
    Catalog::SetTierFacts => "catalog_set_tiers"
  }.freeze

  test "each reader lists the rows of its table" do
    READERS.each do |reader, table|
      assert_equal table, reader.call.table_name
      assert_equal ApplicationRecord.connection.select_value("SELECT COUNT(*) FROM #{table}"), reader.call.count(:all)
    end
  end

  test "the records a reader returns are read only" do
    READERS.each_key do |reader|
      record = reader.call.first

      assert record.readonly?, reader.name
    end
  end

  test "no write goes through a reader, whatever the chain" do
    READERS.each_key do |reader|
      relation = reader.call.where("1 = 1").order(:id)

      %i[update_all delete_all destroy_all].each { |writer| assert_raises(ActiveRecord::ReadOnlyRecord) { relation.public_send(writer) } }
      assert_raises(ActiveRecord::ReadOnlyRecord) { relation.insert_all!([ {} ]) }
      assert_raises(ActiveRecord::ReadOnlyRecord) { relation.create!({}) }
    end
  end

  test "the readers keep the scopes of their model" do
    assert_includes Catalog::CardSeasonFacts.call.rated.to_sql, "rarity"
    assert_not_empty Catalog::SetFacts.call.to_a
  end

  test "the tier and key names are published by the values" do
    assert_equal Catalog::TierTable::METALS + Catalog::TierTable::RANKS + [ Catalog::TierTable::COMPLETE ], Catalog::TierTable::ALL
    assert_match Catalog::SetKind::KEY_FORMAT, "some-key_1"
  end
end
