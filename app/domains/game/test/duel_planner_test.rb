require "test_helper"
require "benchmark"

# The bot's planner plays from its own seat's view: over fixed seeds it beats a player who always takes the safest shot,
# and nothing in what it reads holds the other queue.
class Game::DuelPlannerTest < ActiveSupport::TestCase
  V2 = Game::DuelRules.shooting
  GAMES = 40
  MIN_WINS_SHARE = 0.58

  def random_deck(random)
    loop do
      deck = Array.new(V2::HAND * 2) { V2::Card.new(attack: random.rand(1..10), defence: random.rand(1..5)) }
      return deck if deck.sum { it.attack + it.defence } <= V2::BUDGET
    end
  end

  def view_of(state, role)
    face = ->(of, index) { Game::DuelView::Face.new(index:, attack: state.card(of, index).attack, defence: state.card(of, index).defence, card: nil) }
    Game::DuelView.of(state:, role:, face:)
  end

  def safe_choice(view)
    best = view.options.max_by { [ it.chance, -it.riposte, it.damage ] }
    Game::DuelPlanner::Choice.new(card: best.card, target: best.target)
  end

  def roll_for(state, role, choice, random)
    return unless choice.target

    random.rand(V2.hit_range(state.card(role, choice.card), state.card(V2.other(role), choice.target)))
  end

  # The planner wins (1), loses (0) or draws (0.5) as `planner_role` against the safe shooter, on both decks.
  def play(seed, planner_role)
    random = Random.new(seed)
    decks = { challenger: random_deck(random), opponent: random_deck(random) }
    state = V2.start(first_shooter: :challenger, **decks)
    until state.over?
      role = state.shooter
      view = view_of(state, role)
      choice = role == planner_role ? Game::DuelPlanner.new(view, random:).choice : safe_choice(view)
      state = V2.apply(state, V2::Shot.new(shooter: role, card: choice.card, target: choice.target, roll: roll_for(state, role, choice, random), seum: false))
    end
    state.winner == :draw ? 0.5 : (state.winner == planner_role ? 1.0 : 0.0)
  end

  test "over fixed seeds the planner beats the player who always shoots the safest card" do
    results = (1..GAMES).flat_map { |seed| %i[challenger opponent].map { |role| play(seed, role) } }

    assert_operator results.sum / results.size, :>=, MIN_WINS_SHARE, "the planner won #{results.sum} of #{results.size}"
  end

  test "the planner reads only its view: the other side's queue is a count, never a list of cards" do
    state = V2.start(first_shooter: :challenger, challenger: random_deck(Random.new(1)), opponent: random_deck(Random.new(2)))
    view = view_of(state, :challenger)

    assert_equal V2::HAND, view.theirs.hand.size
    assert_equal [], view.theirs.queue
    assert_equal V2::HAND, view.theirs.queue_count
    assert_includes view.options.map(&:card), view.mine.hand.first.index
  end

  test "it passes nothing and always shoots a card of its hand at a target of the front row" do
    state = V2.start(first_shooter: :challenger, challenger: random_deck(Random.new(3)), opponent: random_deck(Random.new(4)))
    choice = Game::DuelPlanner.new(view_of(state, :challenger), random: Random.new(5)).choice

    assert_includes state.hand(:challenger), choice.card
    assert_includes state.front_row(:opponent), choice.target
  end

  test "an exposed opponent is shot at with no target" do
    state = V2.start(first_shooter: :challenger, challenger: random_deck(Random.new(6)), opponent: random_deck(Random.new(7)))
    state = state.with(remaining: state.remaining.merge(opponent: []))

    assert_nil Game::DuelPlanner.new(view_of(state, :challenger), random: Random.new(8)).choice.target
  end

  test "one shot costs a fraction of a second of planning" do
    state = V2.start(first_shooter: :challenger, challenger: random_deck(Random.new(9)), opponent: random_deck(Random.new(10)))
    view = view_of(state, :challenger)
    seconds = Benchmark.measure { 5.times { Game::DuelPlanner.new(view, random: Random.new(11)).choice } }.total / 5

    puts "\nplanner cost per shot: #{(seconds * 1000).round} ms (#{Game::DuelPlanner::ENDINGS} endings per option, #{view.options.size} options)"
    assert_operator seconds, :<, 1.0
  end
end
