module Catalog
  module SetFacts
    def self.call = ReadOnlyRelation.of(Set.facts)
  end
end
