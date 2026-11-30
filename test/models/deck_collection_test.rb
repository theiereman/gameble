require "test_helper"
require_relative "../support/decks"

# The deck editor's collection: sorted by a call, narrowed by trump and by title, and the cards it recommends for what
# the deck lacks.
class DeckCollectionTest < ActiveSupport::TestCase
  include Decks

  setup do
    @player = accounts_players(:player)
  end

  def entry(ref, game: ref.split(":").first, availability: :available, **given)
    percentiles = Game::DuelStat::STATS.index_with { given.fetch(it, 50.0) }
    DeckEditor::Entry.new(ref:, game:, title: game, season_number: 1, trump_stat: nil, availability:, percentiles:, moves: [], card: nil)
  end

  def coverage_call(key, best: nil) = Game::DeckCoverage::Call.new(stat: key.split("-").first.to_sym, direction: key.split("-").last, best:, good: 0)

  def refs(entries) = entries.map(&:ref)

  test "a call orders the strongest first, the cards with no value in it last, ties to the most popular then as given" do
    entries = [ entry("a:1", release: 80), entry("b:1", release: 10), entry("c:1", release: nil), entry("d:1", release: 10, popularity: 70), entry("e:1", release: 45) ]

    assert_equal %w[d:1 b:1 e:1 a:1 c:1], refs(DeckEditor.ordered(entries, "release-low"))
    assert_equal %w[a:1 e:1 d:1 b:1 c:1], refs(DeckEditor.ordered(entries, "release-high"))
    assert_equal refs(entries), refs(DeckEditor.ordered(entries, "title"))
    assert_equal [ 20, nil ], [ DeckEditor.call_value(entries.first, "release-low"), DeckEditor.call_value(entries.third, "release-high") ]
  end

  test "the editor narrows by trump and by every word of the title, ignoring case and accents, and sorts by a call" do
    pokemon, portal, quake = ranked_cards(@player, 3, titles: [ "Pokémon Red Edition", "Portal", "Quake" ])
    set_percentiles(pokemon, release: 5)
    set_percentiles(portal, release: 95, popularity: 60)
    set_percentiles(quake, popularity: 99)
    _season, (unranked,) = published_cards(1)
    hold(@player, unranked)
    shown = ->(**narrowing) { DeckEditor.new(@player, deck: nil, locale: :en, **narrowing).shown.map(&:title) }

    everything = shown.call
    assert_equal [ "Quake", "Portal", "Pokémon Red Edition" ], everything.first(3)
    assert_equal 4, everything.size
    assert_equal everything, shown.call(sort: "title")
    assert_equal everything, shown.call(query: "  ")
    assert_equal [ "Pokémon Red Edition" ], shown.call(query: "pokemon EDIT")
    assert_empty shown.call(query: "zzz")
    assert_equal [ "Portal", "Pokémon Red Edition" ], shown.call(trump: "release")
    assert_empty shown.call(trump: "circulation")
    assert_equal [ "Pokémon Red Edition", "Quake", "Portal" ], shown.call(sort: "release-low").first(3)
  end

  test "an unknown sort or trump falls back to the default, and a long search is cut" do
    editor = DeckEditor.new(@player, deck: nil, locale: :en, sort: "nowhere", trump: [ "release" ], query: "x" * 500)

    assert_equal [ "popularity-high", "all", Catalog::CollectionGrid::MAX_QUERY ], [ editor.sort, editor.trump, editor.query.size ]
    assert editor.narrowed?
    assert_not DeckEditor.new(@player, deck: nil, locale: :en).narrowed?
  end

  test "it recommends the cards strongest in what the deck lacks, one game once, never one already placed or unavailable" do
    entries = [ entry("a:1", release: 99), entry("b:1", release: 5), entry("c:1", release: 60), entry("a:2", game: "a", release: 98),
      entry("d:1", availability: :reserved, release: 100) ]
    calls = [ coverage_call("release-high"), coverage_call("release-low"), coverage_call("rating-high", best: 95) ]

    assert_equal %w[a:1 b:1], refs(DeckRecommendations.new(entries, placed: [ entries.third ], calls:).picks)
  end

  test "it prefers well-known cards, leaves obscure ones to a deck lacking nothing else, and stops at twelve" do
    known = entry("known:1", popularity: 70, release: 50)
    obscure = entry("obscure:1", popularity: 10, release: 90)

    assert_equal %w[known:1], refs(DeckRecommendations.new([ obscure, known ], placed: [], calls: [ coverage_call("release-high"), coverage_call("popularity-low") ]).picks)
    assert_equal %w[obscure:1 known:1], refs(DeckRecommendations.new([ known, obscure ], placed: [], calls: [ coverage_call("popularity-low") ]).picks)
    many = Array.new(20) { entry("g#{it}:1", popularity: 80) }
    assert_equal 12, DeckRecommendations.new(many, placed: [], calls: [ coverage_call("rating-high") ]).picks.size
  end

  test "the editor recommends only while the collection is not narrowed and the deck has room" do
    ranked_cards(@player, 3).each { set_percentiles(it, popularity: 80) }
    editor = ->(**narrowing) { DeckEditor.new(@player, deck: nil, locale: :en, **narrowing) }

    assert_equal 3, editor.call.recommendations.size
    assert_empty editor.call(sort: "release-low").recommendations
    assert_empty editor.call(trump: "release").recommendations
    assert_empty editor.call(query: "seed").recommendations
  end
end
