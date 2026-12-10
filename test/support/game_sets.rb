require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "holdings"

# Sets of the fixture season and the copies a player holds of their members.
module GameSets
  include CatalogSets
  include Holdings
end
