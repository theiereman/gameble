require "test_helper"
require_relative "support/card_seasons"
require_relative "support/catalog_cards"
require_relative "support/season_records"

class Catalog::CardSearchTest < ActiveSupport::TestCase
  include CardSeasons
  include CatalogCards
  include SeasonRecords

  def search(query, locale: "en", excluding: []) = Catalog::CardSearch.call(query:, locale:, excluding_card_ids: excluding)
  def titles(query, **) = search(query, **).map(&:title)

  test "a title is found whatever its rarity, with its slug, season number and year" do
    assert_equal [ Catalog::CardSearch::Match.new(slug: "tin-soldier", season_number: 1, title: "Tin Soldier", year: 2024) ], search("tin")
    assert_equal [ "Portal" ], titles("PORT")
    assert_equal [ "Golden Crown" ], titles("crown")
  end

  test "the title is read in the locale" do
    assert_equal [ "Soldat de plomb" ], titles("soldat", locale: "fr")
    assert_empty titles("soldat", locale: "en")
  end

  test "a needle under two characters or with only blanks lists nothing" do
    assert_empty search("t")
    assert_empty search("  ")
    assert_empty search("")
    assert_empty search(nil)
  end

  test "a like wildcard in the needle matches nothing but itself" do
    assert_empty search("%%")
    assert_empty search("t_n")
  end

  test "the games already tried are left out" do
    tin = catalog_card_seasons(:common_card_one).card_id

    assert_empty titles("tin", excluding: [ tin ])
    assert_equal [ "Portal" ], titles("port", excluding: [ tin ])
  end

  test "at most three matches, by title" do
    8.times { |index| game_in_season!(season_id: catalog_seasons(:one).id, slug: "zed-#{index}", title: "Zed #{index}") }

    assert_equal (0..2).map { "Zed #{it}" }, titles("zed")
  end

  test "an exact title comes first, then the titles starting with the needle, then the others" do
    season = catalog_seasons(:one).id
    [ "Aaa Zed Tail", "Zed Cave", "Mid Zed", "Zed" ].each_with_index { |title, index| game_in_season!(season_id: season, slug: "rank-#{index}", title:) }

    assert_equal [ "Zed", "Zed Cave", "Aaa Zed Tail" ], titles("zed")
  end

  test "a game is listed once, as its latest published edition, and a draft season is never searched" do
    published = published_season!(number: 2)
    insert_edition!(catalog_card_seasons(:common_card_one).id, season_id: published.id)
    draft = draft_season!(number: 3)
    insert_edition!(catalog_card_seasons(:portal_one).id, season_id: draft.id)

    assert_equal [ [ "tin-soldier", 2 ] ], search("tin").map { [ it.slug, it.season_number ] }
    assert_equal [ [ "portal", 1 ] ], search("portal").map { [ it.slug, it.season_number ] }
  end

  test "an unrated edition is not searched" do
    unrate!([ catalog_card_seasons(:common_card_one).id ])

    assert_empty search("tin")
  end

  test "apostrophes, trademarks, punctuation and accents count for nothing, in the title and in the needle" do
    game_in_season!(season_id: catalog_seasons(:one).id, slug: "shadows", title: "Assassin’s Creed® Shadows™")
    game_in_season!(season_id: catalog_seasons(:one).id, slug: "stalker", title: "S.T.A.L.K.E.R.: Épilogue")

    [ "assassin's creed sha", "assassin’s creed", "ASSASSINS CREED SHA", "creed shadows" ].each do |needle|
      assert_equal [ "Assassin’s Creed® Shadows™" ], titles(needle), needle
    end
    assert_equal [ "S.T.A.L.K.E.R.: Épilogue" ], titles("stalker epilogue")
  end

  test "a close needle still finds the game, after the titles that contain it" do
    season = catalog_seasons(:one).id
    game_in_season!(season_id: season, slug: "shadows", title: "Assassin’s Creed Shadows")

    assert_equal [ "Assassin’s Creed Shadows" ], titles("assassins's creed sha")
    assert_empty titles("zzzz qqqq")
  end

  test "the stored title key and the needle's key follow the same rule" do
    title = "Àssassin’s  Creed®: Shadows™ - Ÿ.É"
    game_in_season!(season_id: catalog_seasons(:one).id, slug: "keyed", title:)

    assert_equal Catalog::SearchKey.of(title), Catalog::CardText.where(title:).pick(:title_key)
  end
end
