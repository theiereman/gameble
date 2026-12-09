require "test_helper"
require "benchmark"

class Game::DeckBuilderTest < ActiveSupport::TestCase
  def candidate(*values) = Game::DeckBuilder::Candidate.new(*values)

  def collection(size, seed: 1)
    random = Random.new(seed)
    Array.new(size) { |index| candidate(index + 1, index / 2 + 1, random.rand(1..10), random.rand(1..5)) }
  end

  def cost(candidates, ids) = candidates.select { ids.include?(it.card_season_id) }.sum(&:cost)

  test "a collection is fieldable with 8 games whose cheapest editions fit the budget" do
    assert_not Game::DeckBuilder.fieldable?(Array.new(7) { candidate(it + 1, it + 1, 1, 1) })
    assert_not Game::DeckBuilder.fieldable?(Array.new(8) { candidate(it + 1, it + 1, 10, 5) })
    assert Game::DeckBuilder.fieldable?(Array.new(8) { candidate(it + 1, it + 1, 9, 1) })
    assert Game::DeckBuilder.fieldable?(Array.new(8) { candidate(it + 1, it + 1, 10, 5) } + Array.new(8) { candidate(it + 20, it + 1, 1, 1) })
  end

  test "the same collection in any order gives the same decks, within budget, with no game twice" do
    candidates = collection(60)

    Game::Deck::RECIPES.each do |recipe|
      ids = Game::DeckBuilder.call(recipe, candidates)
      5.times { |seed| assert_equal ids, Game::DeckBuilder.call(recipe, candidates.shuffle(random: Random.new(seed))) }
      assert_equal 8, ids.size
      assert_operator cost(candidates, ids), :<=, Game::DuelRules.in_force.deck_budget
      assert_equal 8, candidates.select { ids.include?(it.card_season_id) }.map(&:card_id).uniq.size
    end
  end

  test "the deck lists its editions in order of id, whatever their shields" do
    ids = Game::DeckBuilder.call("stars", collection(40, seed: 7))

    assert_equal ids.sort, ids
  end

  test "an edition costs its attack plus the price of its defence" do
    assert_equal [ 3, 4, 6, 7, 8 ], (1..5).map { candidate(1, 1, 2, it).cost }
  end

  test "stars take attack, cults take defence" do
    candidates = [ candidate(1, 1, 10, 1), candidate(2, 2, 1, 5) ] +
      (3..10).map { candidate(it, it, 5, 3) }

    assert_includes Game::DeckBuilder.call("stars", candidates), 1
    assert_includes Game::DeckBuilder.call("cults", candidates), 2
  end

  test "an edition that does not fit leaves room for a cheaper edition of its game" do
    candidates = (1..7).map { candidate(it, it, 10, 1) } + [ candidate(8, 8, 10, 5), candidate(9, 8, 1, 1) ]

    assert_includes Game::DeckBuilder.call("balanced", candidates), 9
  end

  test "fewer than 8 games, or none within the budget, builds nothing" do
    assert_equal [], Game::DeckBuilder.call("stars", collection(14).first(14).select { it.card_id <= 7 })
    assert_equal [], Game::DeckBuilder.call("stars", (1..8).map { candidate(it, it, 10, 5) })
  end

  test "a 2,000-game collection is built in a blink" do
    candidates = (1..2000).map { candidate(it, it, 1 + it % 10, 1 + it % 5) }
    elapsed = Benchmark.measure { Game::DeckBuilder.call("balanced", candidates) }.total
    puts "DeckBuilder 2,000 games: #{(elapsed * 1000).round} ms"

    assert_operator elapsed, :<, 5
  end
end
