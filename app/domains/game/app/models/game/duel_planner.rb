module Game
  # The bot's choice of shot, from what its own seat sees: it plays each option out to the end ENDINGS times, the
  # hidden part of the other queue drawn from the cards it can see, and keeps the option that wins most often, the life it ends with breaking the ties of luck. Every
  # option meets the same endings (the same draws and rolls), so the options are compared on equal luck.
  class DuelPlanner
    ENDINGS = 32
    HIDDEN_FIRST_INDEX = 1_000
    KO_WEIGHT = 50
    DESTROYED_WEIGHT = 0.5
    MARGIN_WEIGHT = 1.0 / 20

    Choice = Data.define(:card, :target)

    def initialize(view, endings: ENDINGS, random: Random.new)
      @view = view
      @endings = endings
      @random = random
      @me = view.role
      @foe = DuelRules.shooting.other(view.role)
    end

    def choice
      seeds = Array.new(@endings) { @random.rand(2**31) }
      best = @view.options.max_by { |option| [ worth(option, seeds), @random.rand ] }
      Choice.new(card: best.card, target: best.target)
    end

    private

    def worth(option, seeds) = seeds.sum { ending(option, Random.new(it)) } / seeds.size.to_f

    def ending(option, rng)
      state = imagined_state(rng)
      state = engine.apply(state, shot_of(state, @me, option.card, option.target, rng))
      state = engine.apply(state, shot_of(state, *greedy(state), rng)) until state.over?
      result(state) + (MARGIN_WEIGHT * (state.lives[@me] - state.lives[@foe]))
    end

    def result(state) = state.winner == :draw ? 0.5 : (state.winner == @me ? 1.0 : 0.0)

    def engine = DuelRules.shooting

    def imagined_state(rng)
      theirs = @view.theirs
      pool = theirs.hand.map { engine::Card.new(attack: it.attack, defence: it.defence) }
      hidden = Array.new(theirs.queue_count) { |position| HIDDEN_FIRST_INDEX + position }
      cards = { @me => faces(@view.mine.hand + @view.mine.queue),
                @foe => faces(theirs.hand).merge(hidden.to_h { [ it, pool.sample(random: rng) ] }) }
      remaining = { @me => cards[@me].keys, @foe => theirs.hand.map(&:index) + hidden }
      engine::State.new(cards:, remaining:, lives: { @me => @view.mine.life, @foe => theirs.life }, shooter: @me,
        passes: { @me => @view.mine.passes, @foe => theirs.passes }, ending: nil, winner: nil, last: nil)
    end

    def faces(list) = list.to_h { [ it.index, engine::Card.new(attack: it.attack, defence: it.defence) ] }

    def shot_of(state, role, card, target, rng)
      roll = rng.rand(engine.hit_range(state.card(role, card), state.card(engine.other(role), target))) if target
      engine::Shot.new(shooter: role, card:, target:, roll:, seum: false)
    end

    def greedy(state)
      role = state.shooter
      best = engine.figures(state, role).max_by { |figures| appeal(state, role, figures) }
      [ role, best.card, best.target ]
    end

    # What a shot is worth in life, a destroyed card counting as the shots it will never fire.
    def appeal(state, role, figures)
      chance = figures.chance.to_f
      target = figures.target && state.card(engine.other(role), figures.target)
      damage = figures.damage + (figures.badges.include?(:ko) ? KO_WEIGHT : 0) + (target ? target.attack * DESTROYED_WEIGHT : 0)
      riposte = figures.riposte + (figures.badges.include?(:riposte_ko) ? KO_WEIGHT : 0)
      (chance * damage) - ((1 - chance) * riposte)
    end
  end
end
