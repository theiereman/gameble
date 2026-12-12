# How do the three game-made decks fare against each other in the current duel? Run: bin/rails runner <this file> [duels]
E = Game::DuelRules::V2
B = Game::DeckBuilder
RNG = Random.new(42)
DUELS = (ARGV[0] || 1500).to_i
RECIPES = %w[stars cults balanced].freeze

def collection(size = 150)
  Array.new(size) { |i| B::Candidate.new(card_season_id: i, card_id: i, attack: RNG.rand(1..10), defence: RNG.rand(1..5)) }
end

POOL = Array.new(60) do
  cards = collection
  RECIPES.to_h { |recipe| [ recipe, B.call(recipe, cards).map { |id| E::Card.new(attack: cards[id].attack, defence: cards[id].defence) } ] }
end

def appeal(state, role, f)
  chance = f.chance.to_f
  target = f.target && state.card(E.other(role), f.target)
  damage = f.damage + (f.badges.include?(:ko) ? 50 : 0) + (target ? target.attack * 0.5 : 0)
  riposte = f.riposte + (f.badges.include?(:riposte_ko) ? 50 : 0)
  (chance * damage) - ((1 - chance) * riposte)
end

def duel(deck_a, deck_b)
  state = E.start(first_shooter: E::ROLES.sample(random: RNG), challenger: deck_a, opponent: deck_b)
  until state.over?
    role = state.shooter
    f = E.figures(state, role).max_by { appeal(state, role, it) }
    roll = RNG.rand(E.hit_range(state.card(role, f.card), state.card(E.other(role), f.target))) if f.target
    state = E.apply(state, E::Shot.new(shooter: role, card: f.card, target: f.target, roll:, seum: false))
  end
  state.winner == :challenger ? 1.0 : (state.winner == :draw ? 0.5 : 0.0)
end

RECIPES.each do |recipe|
  sample = POOL.first[recipe]
  puts format("%-9s ATQ %d DEF %d  %s", recipe, POOL.sum { |p| p[recipe].sum(&:attack) } / POOL.size, POOL.sum { |p| p[recipe].sum(&:defence) } / POOL.size,
    sample.map { "#{it.attack}/#{it.defence}" }.join(" "))
end
RECIPES.combination(2).each do |a, b|
  wins = DUELS.times.sum { duel(POOL.sample(random: RNG)[a], POOL.sample(random: RNG)[b]) }
  puts format("  %-9s beats %-9s %.1f %%", a, b, 100 * wins / DUELS)
end
