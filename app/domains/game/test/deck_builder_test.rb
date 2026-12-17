require "test_helper"
require "benchmark"

class Game::DeckBuilderTest < ActiveSupport::TestCase
  def candidate(*values) = Game::DeckBuilder::Candidate.new(*values)

  def collection(size, seed: 1)
    random = Random.new(seed)
    Array.new(size) { |index| candidate(index + 1, index / 2 + 1, random.rand(1..10), random.rand(1..5)) }
  end

  def fielded(candidates, ids) = candidates.select { ids.include?(it.card_season_id) }

  def cost(candidates, ids) = fielded(candidates, ids).sum(&:cost)

  def totals(candidates, recipe)
    cards = fielded(candidates, Game::DeckBuilder.call(recipe, candidates))
    [ cards.sum(&:attack), cards.sum(&:defence) ]
  end

  test "a collection is fieldable when every recipe has its smallest deck of games within its cost ceiling and the budget" do
    assert_not Game::DeckBuilder.fieldable?(Array.new(7) { candidate(it + 1, it + 1, 8, 1) })
    assert_not Game::DeckBuilder.fieldable?(Array.new(8) { candidate(it + 1, it + 1, 10, 5) })
    assert Game::DeckBuilder.fieldable?(Array.new(8) { candidate(it + 1, it + 1, 1, 1) })
    assert Game::DeckBuilder.fieldable?(Array.new(8) { candidate(it + 1, it + 1, 5, 3) })
    assert Game::DeckBuilder.fieldable?(Array.new(8) { candidate(it + 1, it + 1, 10, 5) } + Array.new(8) { candidate(it + 20, it + 1, 5, 3) })
  end

  test "a collection that is not fieldable gives no deck" do
    candidates = Array.new(7) { candidate(it + 1, it + 1, 5, 3) }

    Game::Deck::RECIPES.each { assert_equal [], Game::DeckBuilder.call(it, candidates) }
  end

  test "the same collection in any order gives the same decks, within budget, with no game twice" do
    candidates = collection(200)

    Game::Deck::RECIPES.each do |recipe|
      ids = Game::DeckBuilder.call(recipe, candidates)
      5.times { |seed| assert_equal ids, Game::DeckBuilder.call(recipe, candidates.shuffle(random: Random.new(seed))) }
      assert_includes Game::DuelRules.of_kind(:lanes)::DECK_SIZES, ids.size
      assert_operator cost(candidates, ids), :<=, Game::DuelRules.of_kind(:lanes).deck_budget
      assert_equal ids.size, fielded(candidates, ids).map(&:card_id).uniq.size
      assert fielded(candidates, ids).all? { Game::DeckBuilder.rules.game_deck_recipe(recipe).costs.cover?(it.cost) }
    end
  end

  test "a large collection gives each recipe its size as close to the budget as it allows" do
    candidates = collection(2000, seed: 2)

    sizes = Game::Deck::RECIPES.to_h { |recipe| [ recipe, Game::DeckBuilder.call(recipe, candidates).size ] }
    costs = Game::Deck::RECIPES.map { cost(candidates, Game::DeckBuilder.call(it, candidates)) }

    assert_equal({ "stars" => 8, "cults" => 9, "balanced" => 10 }, sizes)
    assert_equal [ Game::DuelRules.of_kind(:lanes).deck_budget ] * 3, costs
  end

  test "a collection holding every pair of values gives three different shapes of attack and defence" do
    pairs = (1..10).to_a.product((1..5).to_a) * 12
    candidates = pairs.each_with_index.map { |(attack, defence), index| candidate(index + 1, index + 1, attack, defence) }

    stars, cults, balanced = %w[stars cults balanced].map { totals(candidates, it) }

    assert_operator stars[0], :>, balanced[0]
    assert_operator balanced[0], :>, cults[0]
    assert_operator cults[1], :>, balanced[1]
    assert_operator balanced[1], :>, stars[1]
  end

  test "the deck lists its editions in order of id" do
    ids = Game::DeckBuilder.call("stars", collection(40, seed: 7))

    assert_equal ids.sort, ids
  end

  test "an edition costs its attack plus the price of its defence" do
    assert_equal [ 3, 4, 6, 7, 8 ], (1..5).map { candidate(1, 1, 2, it).cost }
  end

  test "stars take attack, cults take defence" do
    candidates = [ candidate(1, 1, 10, 1), candidate(2, 2, 2, 5) ] +
      (3..10).map { candidate(it, it, 5, 3) }

    assert_includes Game::DeckBuilder.call("stars", candidates), 1
    assert_includes Game::DeckBuilder.call("cults", candidates), 2
  end

  test "an edition that does not fit leaves room for a cheaper edition of its game" do
    candidates = (1..7).map { candidate(it, it, 10, 1) } + [ candidate(8, 8, 7, 4), candidate(9, 8, 6, 1) ]

    assert_includes Game::DeckBuilder.call("balanced", candidates), 9
  end

  test "a collection of cheap cards takes more of them, up to 12, to spend the budget" do
    candidates = (1..20).map { candidate(it, it, 5, 1) }

    assert_equal [ 12 ] * 3, Game::Deck::RECIPES.map { Game::DeckBuilder.call(it, candidates).size }
  end

  test "a small collection gets the largest deck its budget allows, down to 8" do
    candidates = (1..12).map { candidate(it, it, 10, 5) }

    assert_equal [], Game::DeckBuilder.call("stars", candidates)
    assert_equal 8, Game::DeckBuilder.call("stars", (1..12).map { candidate(it, it, 9, 1) }.first(8)).size
    assert_equal 8, Game::DeckBuilder.call("balanced", (1..12).map { candidate(it, it, 7, 1) }.first(8)).size
    assert_equal 9, Game::DeckBuilder.call("balanced", (1..12).map { candidate(it, it, 7, 1) }.first(9)).size
  end

  test "a 2,000-game collection is built in a blink" do
    candidates = (1..2000).map { candidate(it, it, 1 + it % 10, 1 + it % 5) }
    elapsed = Benchmark.measure { Game::DeckBuilder.call("balanced", candidates) }.total
    puts "DeckBuilder 2,000 games: #{(elapsed * 1000).round} ms"

    assert_operator elapsed, :<, 5
  end
end
