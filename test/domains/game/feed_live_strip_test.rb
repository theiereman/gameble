require "test_helper"
require_relative "../../support/game_packs"
require_relative "../../support/game_sets"
require_relative "../../support/catalog_seeds"
require_relative "../../support/feed_scenario"
require_relative "../../../app/domains/game/test/support/feed_entries"

class Game::FeedLiveStripTest < ActiveSupport::TestCase
  include GamePacks
  include GameSets
  include CatalogSeeds
  include FeedScenario
  include FeedEntries

  test "a private player's set entry is stored but hidden from a visitor" do
    members = [ fixture_tier_ids[0], *unheld_cards(4) ]
    insert_set(members, { complete: 5 })
    @player.update!(visibility: :private)

    open_pack(@player, members)

    assert_equal 1, set_feed_entries.count
    assert_empty Game::FeedEntries.call(nil)
    assert_empty Game::FeedEntries.call(nil, kind: LiveStream::TICKER_KINDS)
  end
end
