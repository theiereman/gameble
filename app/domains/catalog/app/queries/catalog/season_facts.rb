module Catalog
  module SeasonFacts
    def self.call = ReadOnlyRelation.of(Season.facts.select(:published_at))
  end
end
