require "test_helper"
require "support/catalog_seeds"
require_relative "../../catalog/test/support/catalog_records"
require_relative "../../catalog/test/support/card_season_records"

# Steam::DraftTags: the tags of the draft's cards, named as Steam names them,
# with the games that carry each.
class Steam::DraftTagsTest < ActiveSupport::TestCase
  include CatalogSeeds
  include CatalogRecords
  include CardSeasonRecords

  setup do
    draft = seed_card_seasons(distinct_scores(3))
    tag_season_cards(draft.id, [ %w[roguelite pixel_graphics], %w[roguelite], %w[unlisted_tag] ])
    Steam::Tag.insert_all([ { tagid: 1, name: "Roguelite" }, { tagid: 2, name: "Pixel Graphics" } ])
  end

  test "each tag is named after Steam's English name, with its game count, the most carried first" do
    entries = Steam::DraftTags.call

    assert_equal [ [ "roguelite", "Roguelite", 2 ], [ "pixel_graphics", "Pixel Graphics", 1 ], [ "unlisted_tag", "Unlisted tag", 1 ] ],
      entries.map { [ it.key, it.name, it.game_count ] }
  end

  test "without a draft there is no tag" do
    delete_draft_seasons!

    assert_empty Steam::DraftTags.call
  end
end
