require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/game/test/support/allocations"
require_relative "game_packs"
require_relative "holdings"

# Publishes a second season over the fixtures' five card-seasons, with one
# theme set of four tiers, and puts the players back before its allocation.
module SecondSeason
  include Holdings
  include GamePacks
  include CatalogSets
  include Allocations

  def publish_second_season(holder, held: fixture_tier_ids.first(3))
    season, _cards, set = publish_fixture_season_copy(number: 2)
    held.each { hold(holder, it) }
    mark_allocation_received(holder, 1)
    [ season, set ]
  end
end
