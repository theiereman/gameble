module Catalog
  module CardSeasonFacts
    def self.call = ReadOnlyRelation.of(CardSeason.facts)
  end
end
