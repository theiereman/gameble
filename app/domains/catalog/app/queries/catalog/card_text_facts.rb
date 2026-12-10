module Catalog
  module CardTextFacts
    def self.call = ReadOnlyRelation.of(CardText.facts)
  end
end
