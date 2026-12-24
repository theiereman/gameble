require "test_helper"
require_relative "../support/catalog_seeds"
require_relative "../support/game_sets"

# SetSearch: the season's sets whose name or kind holds the query, accents
# and case ignored, names starting with it first; and those of one kind
# whose name holds it, for the grid's set filter.
class SetSearchTest < ActiveSupport::TestCase
  include CatalogSeeds
  include GameSets

  setup do
    @season, @cards = published_cards(1)
  end

  def set(kind, key, params) = insert_set(@cards, {}, kind:, key:, params:, season: @season)
  def names(query, locale: :en)
    I18n.with_locale(locale) do
      SetBrowser.new(season: @season, player: accounts_players(:player), own_sets: {}, goals: GoalMarks::NONE, filters: { q: query }).entries.map { SetLabel.for(it.set) }
    end
  end

  test "by name in the locale, accents and case ignored, names starting with the query first, then by name" do
    set("theme", "roguelike", { "theme" => "roguelike" })
    set("theme", "rpg", { "theme" => "rpg" })
    set("theme", "horror", { "theme" => "horror" })
    set("studio", "pere", { "studio" => "Père Games" })
    set("hall_of_fame", "mal-aimes", { "hall_of_fame" => "mal-aimes" })

    assert_equal [ "Roguelike", "RPG", "Horror" ], names("  R ").first(3)
    assert_equal [ "Père Games" ], names("PERE")
    assert_equal [ "Père Games" ], names("père")
    assert_equal [ "Les Mal-aimés" ], names("aimes", locale: :fr)
    assert_equal [ "The Unloved" ], names("unloved", locale: :en)
    assert_empty names("unloved", locale: :fr)
  end

  test "a name in a non-Latin script is found by it, and a question mark finds nothing" do
    set("studio", "x-capcom", { "studio" => "カプコン" })
    set("franchise", "x-sword", { "franchise" => "검과 마법" })
    set("theme", "rpg", { "theme" => "rpg" })

    assert_equal [ "カプコン" ], names("カプ")
    assert_equal [ "검과 마법" ], names("마법")
    assert_empty names("?")
  end

  test "by the kind's name in the locale" do
    set("theme", "rpg", { "theme" => "rpg" })
    set("ufo", "ufos", {})
    set("hall_of_fame", "pepites", { "hall_of_fame" => "pepites" })

    assert_equal [ "RPG" ], names("thème", locale: :fr)
    assert_equal [ "Les OVNI" ], names("ovni", locale: :fr)
    assert_equal [ "Hidden Gems" ], names("hall of", locale: :en)
    assert_equal [ "Les Pépites" ], names("palmares", locale: :fr)
  end

  test "a long query is cut to a hundred characters" do
    assert_equal "a" * 100, SetSearch.clean(" #{"a" * 120} ")
  end

  def in_kind(kind, query, locale: :en, **options)
    result = SetSearch.in_kind(season: @season, kind:, query:, locale:, **options)
    I18n.with_locale(locale) { [ result.sets.map { SetLabel.for(it) }, result.count ] }
  end

  test "in a kind, by name only, accents and case ignored, names starting with the text first, then by name" do
    set("franchise", "dark-souls", { "franchise" => "Dark Souls" })
    set("franchise", "the-dark-pictures", { "franchise" => "The Dark Pictures" })
    set("franchise", "darksiders", { "franchise" => "Darksiders" })
    set("franchise", "halo", { "franchise" => "Halo" })
    set("studio", "dark-studio", { "studio" => "Dark Studio" })
    set("theme", "roguelike", { "theme" => "roguelike" })

    assert_equal [ [ "Dark Souls", "Darksiders", "The Dark Pictures" ], 3 ], in_kind("franchise", " DARK ")
    assert_equal [ [ "Roguelike" ], 1 ], in_kind("theme", "rogué", locale: :fr)
    assert_equal [ [], 0 ], in_kind("franchise", "franchise")
    assert_equal [ [], 0 ], in_kind("studio", "zzz")
  end

  test "a blank text lists the kind's first twelve sets by name, with the count of all" do
    20.times { |index| set("studio", "studio-#{index}", { "studio" => format("Studio %02d", index) }) }
    set("hall_of_fame", "pepites", { "hall_of_fame" => "pepites" })
    set("hall_of_fame", "intouchables", { "hall_of_fame" => "intouchables" })

    assert_equal [ (0...12).map { format("Studio %02d", it) }, 20 ], in_kind("studio", "  ")
    assert_equal [ [ "Les Intouchables", "Les Pépites" ], 2 ], in_kind("hall_of_fame", "", locale: :fr)
    assert_equal [ [ "Hidden Gems" ], 2 ], in_kind("hall_of_fame", nil, limit: 1)
  end

  test "the sets left out are skipped without shrinking the list, and still counted" do
    14.times { |index| set("theme", "theme-#{index}", { "theme" => format("theme_%02d", index) }) }

    names, count = in_kind("theme", "", except: [ [ "theme", "theme-0" ], [ "studio", "theme-1" ] ])
    assert_equal 12, names.size
    assert_equal "Theme 01", names.first
    assert_equal 14, count
  end

  test "by name among every kind, nothing until something is typed" do
    set("franchise", "dark-souls", { "franchise" => "Dark Souls" })
    set("studio", "dark-studio", { "studio" => "Dark Studio" })
    set("theme", "roguelike", { "theme" => "roguelike" })

    found = SetSearch.by_name(season: @season, query: " dark ", locale: :en)
    assert_equal [ %w[dark-souls dark-studio], 2 ], [ found.sets.map(&:key), found.count ]
    assert_queries_count(0) { assert_equal SetSearch::NONE, SetSearch.by_name(season: @season, query: "  ", locale: :en) }
    assert_queries_count(0) { assert_equal SetSearch::NONE, SetSearch.by_name(season: nil, query: "dark", locale: :en) }
  end

  test "in a kind, one query whatever the number of sets; nothing without a season" do
    set("studio", "valve", { "studio" => "Valve" })

    assert_queries_count(1) { SetSearch.in_kind(season: @season, kind: "studio", query: "", locale: :en) }
    assert_queries_count(0) { assert_equal SetSearch::NONE, SetSearch.in_kind(season: nil, kind: "studio", query: "v", locale: :en) }
  end
end
