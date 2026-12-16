require "test_helper"

class Catalog::FactReadersTest < ActiveSupport::TestCase
  READERS = [
    Catalog::CardFacts, Catalog::CardTextFacts, Catalog::CardSeasonFacts, Catalog::SeasonFacts, Catalog::SetFacts,
    Catalog::SetMembershipFacts, Catalog::SetTierFacts
  ].freeze

  test "the records a reader returns are read only" do
    READERS.each do |reader|
      record = reader.call.first

      assert record.readonly?, reader.name
    end
  end

  test "no write goes through a reader, whatever the chain" do
    READERS.each do |reader|
      relation = reader.call.where("1 = 1").order(:id)

      %i[update_all delete_all destroy_all].each { |writer| assert_raises(ActiveRecord::ReadOnlyRecord) { relation.public_send(writer) } }
      assert_raises(ActiveRecord::ReadOnlyRecord) { relation.insert_all!([ {} ]) }
      assert_raises(ActiveRecord::ReadOnlyRecord) { relation.create!({}) }
    end
  end
end
