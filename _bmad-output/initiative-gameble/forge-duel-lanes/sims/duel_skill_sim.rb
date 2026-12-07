# How much does the choice of shot weigh in the current duel? Run: bin/rails runner <this file> [duels]
E = Game::DuelRules::V2
B = Game::DeckBuilder
RNG = Random.new(42)
DUELS = (ARGV[0] || 2000).to_i

def collection(size = 150)
  Array.new(size) { |i| B::Candidate.new(card_season_id: i, card_id: i, attack: RNG.rand(1..10), defence: RNG.rand(1..5)) }
end

def decks_of(cards)
  %w[stars cults balanced].filter_map do |recipe|
    ids = B.call(recipe, cards)
    ids.map { |id| cards[id] }.map { E::Card.new(attack: it.attack, defence: it.defence) } if ids.size == 8
  end
end

POOL = Array.new(60) { decks_of(collection) }.flatten(1)

def appeal(state, role, f)
  chance = f.chance.to_f
  target = f.target && state.card(E.other(role), f.target)
  damage = f.damage + (f.badges.include?(:ko) ? 50 : 0) + (target ? target.attack * 0.5 : 0)
  riposte = f.riposte + (f.badges.include?(:riposte_ko) ? 50 : 0)
  (chance * damage) - ((1 - chance) * riposte)
end

def shot(state, role, card, target, rng)
  roll = rng.rand(E.hit_range(state.card(role, card), state.card(E.other(role), target))) if target
  E::Shot.new(shooter: role, card:, target:, roll:, seum: false)
end

def finish(state, rng)
  until state.over?
    f = POLICIES[:greedy].call(state, state.shooter, rng)
    state = E.apply(state, shot(state, state.shooter, f.card, f.target, rng))
  end
  state
end

POLICIES = {
  random: ->(state, role, rng) { E.figures(state, role).sample(random: rng) },
  # "always the lowest DEF": strongest card of the hand on the weakest shield
  lowdef: lambda { |state, role, _|
    E.figures(state, role).max_by { |f| [ f.target ? -state.card(E.other(role), f.target).defence : 0, state.card(role, f.card).attack ] }
  },
  instinct: lambda { |state, role, _|
    options = E.figures(state, role)
    safe = options.reject { it.badges.include?(:riposte_ko) }
    (safe.empty? ? options : safe).max_by(&:chance)
  },
  greedy: ->(state, role, _) { E.figures(state, role).max_by { |f| appeal(state, role, f) } },
  # upper bound: sees both queues, plays every option out 16 times
  planner: lambda { |state, role, rng|
    seeds = Array.new(16) { rng.rand(2**31) }
    E.figures(state, role).max_by do |f|
      seeds.sum do |seed|
        r = Random.new(seed)
        final = finish(E.apply(state, shot(state, role, f.card, f.target, r)), r)
        (final.winner == role ? 1.0 : (final.winner == :draw ? 0.5 : 0.0)) + (final.lives[role] - final.lives[E.other(role)]) / 20.0
      end
    end
  }
}.freeze

def duel(a, b, stats = nil)
  seats = { challenger: a, opponent: b }
  state = E.start(first_shooter: E::ROLES.sample(random: RNG), challenger: POOL.sample(random: RNG), opponent: POOL.sample(random: RNG))
  shots = 0
  until state.over?
    role = state.shooter
    f = POLICIES[seats[role]].call(state, role, RNG)
    if stats && f.target
      front = state.front_row(E.other(role)).map { state.card(E.other(role), it).defence }
      stats[:turns] += 1
      stats[:lowest] += 1 if state.card(E.other(role), f.target).defence == front.min
      stats[:chance] += f.chance.to_f
    end
    state = E.apply(state, shot(state, role, f.card, f.target, RNG))
    shots += 1
  end
  [ state.winner, shots ]
end

def rate(a, b, n)
  wins = n.times.sum do
    winner, = duel(a, b)
    winner == :challenger ? 1.0 : (winner == :draw ? 0.5 : 0.0)
  end
  puts format("  %-9s beats %-9s %.1f %%  (%d duels)", a, b, 100 * wins / n, n)
end

puts "Decks: #{POOL.size}, e.g. #{POOL.first.map { [ it.attack, it.defence ] }.inspect}"
rate(:greedy, :random, DUELS)
rate(:instinct, :random, DUELS)
rate(:lowdef, :random, DUELS)
rate(:greedy, :lowdef, DUELS)
rate(:greedy, :instinct, DUELS)
rate(:planner, :greedy, DUELS / 8)
rate(:planner, :random, DUELS / 8)

stats = Hash.new(0.0)
shots = Array.new(DUELS) { duel(:greedy, :greedy, stats).last }
puts format("  greedy aims at the lowest DEF of the front row on %.0f %% of its shots; mean shown chance %.0f %%; %.1f shots a duel",
  100 * stats[:lowest] / stats[:turns], 100 * stats[:chance] / stats[:turns], shots.sum.to_f / shots.size)

# Same two decks, same seats, same players, replayed: how often does the result flip on the rolls alone?
flips = Array.new(300) do
  decks = [ POOL.sample(random: RNG), POOL.sample(random: RNG) ]
  wins = Array.new(40) do
    state = finish(E.start(first_shooter: :challenger, challenger: decks[0], opponent: decks[1]), RNG)
    state.winner == :challenger ? 1.0 : (state.winner == :draw ? 0.5 : 0.0)
  end.sum / 40
  [ wins, 1 - wins ].min
end
puts format("  same decks, same play, replayed: the less likely side still wins %.0f %% of the time", 100 * flips.sum / flips.size)
