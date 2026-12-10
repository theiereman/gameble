require "test_helper"
require "benchmark"

# The bot's planner over decks drawn as the bot draws them, with no database.
class Game::LanesPlannerTest < ActiveSupport::TestCase
  V3 = Game::DuelRules.of_kind(:lanes)
  DUELS = 2_000
  SLICES = 4
  MEASURED_AGAINST_A_LANE_A_TURN = 200
  MIN_WINS_SHARE = 0.85

  def random_deck(random)
    pool = Array.new(Game::BotDeck::POOL) { Game::BotDeck::Candidate.new(card_season_id: it, attack: random.rand(1..10), defence: random.rand(1..5)) }
    Game::BotDeck.pick(pool).map { V3::Card.new(attack: it.attack, defence: it.defence) }
  end

  def allowed(board, hand, role)
    sets = (0..V3::MOST_CARDS_A_TURN).flat_map { hand.combination(it).to_a }
    sets.flat_map do |cards|
      V3::LANES.to_a.repeated_permutation(cards.size).map { |lanes| cards.zip(lanes).map { |card, lane| V3::Placement.new(card:, lane:) } }
    end.reject { V3.refusal(board, hand, role, it) }
  end

  def at_random(board, hand, role, random) = allowed(board, hand, role).sample(random:)

  def whole_budget_on_a_new_lane(board, hand, role, random)
    lane = V3::LANES.to_a[(board.turn - 1) % V3::LANES.size]
    allowed(board, hand, role).max_by do |placements|
      [ placements.all? { it.lane == lane } ? 1 : 0, placements.sum { board.card(role, it.card).cost }, random.rand ]
    end
  end

  def planned(board, hand, role, random) = Game::LanesPlanner.new(board:, role:, hand:, random:).placements

  # The planner wins (1), loses (0) or draws (0.5) as the challenger of odd seeds and the opponent of even ones.
  def play(seed, against)
    random = Random.new(seed)
    me = seed.odd? ? :challenger : :opponent
    decks = V3::ROLES.index_with { random_deck(random) }
    orders = V3::ROLES.index_with { (0...decks.fetch(it).size).to_a.shuffle(random:) }
    board = V3.start(mode: :practice, **decks)
    until board.over?
      placements = V3::ROLES.index_with do |role|
        hand = V3.hand(board, role, orders.fetch(role))
        send(role == me ? :planned : against, board, hand, role, random)
      end
      board = V3.reveal(board, **placements)
    end
    return 0.5 if board.result == :draw

    board.result == me ? 1.0 : 0.0
  end

  def share(seeds, against) = seeds.sum { play(it, against) } / seeds.size.to_f

  (1..DUELS).each_slice(DUELS / SLICES) do |seeds|
    test "over seeded duels #{seeds.first} to #{seeds.last} the planner beats random legal play" do
      won = share(seeds, :at_random)

      puts "\nlanes planner against random legal play: #{(100 * won).round(1)} % of duels #{seeds.first} to #{seeds.last}"
      assert_operator won, :>=, MIN_WINS_SHARE
    end
  end

  test "the planner's rate against the whole budget on a new lane each turn is reported" do
    won = share(1..MEASURED_AGAINST_A_LANE_A_TURN, :whole_budget_on_a_new_lane)

    puts "\nlanes planner against the whole budget on a new lane each turn: #{(100 * won).round(1)} % of #{MEASURED_AGAINST_A_LANE_A_TURN} duels"
    assert_includes 0.0..1.0, won
  end

  test "one turn costs a fraction of a second of planning" do
    board = V3.start(mode: :practice, challenger: random_deck(Random.new(1)), opponent: random_deck(Random.new(2)))
    hand = V3.hand(board, :opponent, (0...Game::FrozenDeck::SIZE).to_a)
    seconds = Benchmark.realtime { 5.times { planned(board, hand, :opponent, Random.new(3)) } } / 5

    puts "\nlanes planner cost per first turn: #{(seconds * 1000).round} ms (#{allowed(board, hand, :opponent).size} placements)"
    assert_operator seconds, :<, 1.0
  end

  test "it places nothing only on a turn with no room" do
    board = V3.start(mode: :practice, challenger: random_deck(Random.new(4)), opponent: random_deck(Random.new(5)))
    dear = board.with(cards: board.cards.merge(opponent: Array.new(8) { V3::Card.new(attack: 30, defence: 5) }))

    assert_not_empty planned(board, (0..3).to_a, :opponent, Random.new(6))
    assert_empty planned(dear, (0..3).to_a, :opponent, Random.new(6))
  end
end
