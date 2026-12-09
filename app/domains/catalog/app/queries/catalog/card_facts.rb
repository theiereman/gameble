module Catalog
  module CardFacts
    def self.call = ReadOnlyRelation.of(Card.facts)
  end
end
