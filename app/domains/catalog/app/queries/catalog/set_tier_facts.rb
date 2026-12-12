module Catalog
  module SetTierFacts
    def self.call = ReadOnlyRelation.of(SetTier.facts)
  end
end
