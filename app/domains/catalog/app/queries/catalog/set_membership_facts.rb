module Catalog
  module SetMembershipFacts
    def self.call = ReadOnlyRelation.of(SetMembership.facts)
  end
end
