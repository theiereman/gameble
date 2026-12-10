require "test_helper"

class Game::DuelRulesV2Test < ActiveSupport::TestCase
  def rules = Game::DuelRules::V2

  def card(attack, defence) = rules::Card.new(attack:, defence:)

  def deck(*pairs) = pairs.map { card(*it) }

  def filler(count = 8) = Array.new(count) { card(5, 3) }

  def start(challenger: filler, opponent: filler, first: :challenger)
    rules.start(first_shooter: first, challenger:, opponent:)
  end

  def shot(role, card, target, roll = 0, seum: false) = rules::Shot.new(shooter: role, card:, target:, roll:, seum:)

  test "the first shooter has 22 life, the second 21, and each hand is the first 4 cards with a front row of 3" do
    state = start(first: :opponent)

    assert_equal({ opponent: 22, challenger: 21 }, state.lives)
    assert_equal [ 0, 1, 2, 3 ], state.hand(:challenger)
    assert_equal [ 0, 1, 2 ], state.front_row(:challenger)
  end

  test "the version resolves to its rules" do
    assert_equal Game::DuelRules, Game::DuelRules.for(1)
    assert_equal rules, Game::DuelRules.for(2)
    assert_equal Game::DuelRules::V3, Game::DuelRules.for(3)
    assert_raises(KeyError) { Game::DuelRules.for(4) }
  end

  test "a hit destroys the target, hurts the opponent by ATQ - DEF and refills the hands" do
    state = start(challenger: deck([ 8, 2 ], *filler(7).map { [ 5, 3 ] }), opponent: deck([ 3, 3 ], *filler(7).map { [ 5, 3 ] }))
    after = rules.apply(state, shot(:challenger, 0, 0, 0))

    assert after.last.hit
    assert_equal 21 - 5, after.lives[:opponent]
    assert_equal [ 1, 2, 3, 4 ], after.remaining[:opponent].first(4)
    assert_equal [ 1, 2, 3, 4 ], after.hand(:challenger)
    assert_equal :opponent, after.shooter
  end

  test "a miss leaves the target and the riposte hurts the shooter by the target's ATQ - the shooting card's DEF" do
    state = start(challenger: deck([ 2, 1 ], *filler(7).map { [ 5, 3 ] }), opponent: deck([ 9, 5 ], *filler(7).map { [ 5, 3 ] }))
    roll = 100 * 2
    after = rules.apply(state, shot(:challenger, 0, 0, roll))

    refute after.last.hit
    assert_equal 22 - 8, after.lives[:challenger]
    assert_equal 0, after.remaining[:opponent].first
    assert_not_includes after.remaining[:challenger], 0
  end

  test "the roll hits below 100 times the ATQ, and seum adds 20 points of chance" do
    attacker = card(4, 4)
    defender = card(4, 4)

    assert rules.hit?(attacker, defender, 399)
    refute rules.hit?(attacker, defender, 400)
    assert rules.hit?(attacker, defender, 559, seum: true)
    refute rules.hit?(attacker, defender, 560, seum: true)
  end

  test "the chances run from 17 percent to 91 percent" do
    low = rules.figures(start(challenger: deck([ 1, 1 ], *filler(7).map { [ 5, 3 ] }), opponent: deck(*Array.new(8) { [ 5, 5 ] })), :challenger)
    high = rules.figures(start(challenger: deck([ 10, 1 ], *filler(7).map { [ 5, 3 ] }), opponent: deck(*Array.new(8) { [ 1, 1 ] })), :challenger)

    assert_equal 17, low.map(&:chance_percent).min
    assert_equal 91, high.map(&:chance_percent).max
  end

  test "figures give every hand and target pair its chance, damage, riposte and badges" do
    state = start(challenger: deck([ 9, 1 ], *filler(7).map { [ 5, 3 ] }), opponent: deck([ 6, 2 ], *filler(7).map { [ 5, 3 ] }))
    figures = rules.figures(state, :challenger)

    assert_equal 12, figures.size
    first = figures.first
    assert_equal [ 0, 0, 7, 5 ], [ first.card, first.target, first.damage, first.riposte ]
    assert_equal Rational(9, 11), first.chance
  end

  test "a hit that would end the duel is badged ko, a miss that would end it riposte_ko" do
    state = start(challenger: deck([ 10, 1 ], *filler(7).map { [ 5, 3 ] }), opponent: deck([ 10, 1 ], *filler(7).map { [ 5, 3 ] }))
    state = state.with(lives: { challenger: 9, opponent: 9 })
    figure = rules.figures(state, :challenger).first

    assert_equal [ :ko, :riposte_ko ], figure.badges
  end

  test "a duel is lost on the shooter's own riposte" do
    state = start(challenger: deck([ 1, 1 ], *filler(7).map { [ 5, 3 ] }), opponent: deck([ 10, 1 ], *filler(7).map { [ 5, 3 ] }))
    state = state.with(lives: { challenger: 9, opponent: 21 })
    after = rules.apply(state, shot(:challenger, 0, 0, 199))

    assert_equal [ :own_riposte_ko, :opponent ], [ after.ending, after.winner ]
  end

  test "a hit that empties the life of the opponent wins by ko" do
    state = start(challenger: deck([ 10, 1 ], *filler(7).map { [ 5, 3 ] }), opponent: deck([ 1, 1 ], *filler(7).map { [ 5, 3 ] }))
    after = rules.apply(state.with(lives: { challenger: 22, opponent: 9 }), shot(:challenger, 0, 0, 0))

    assert_equal [ :ko, :challenger ], [ after.ending, after.winner ]
    assert_raises(rules::IllegalShot) { rules.apply(after, shot(:opponent, 0, 0)) }
  end

  test "an exposed player is hit for the full ATQ with no roll and no riposte" do
    state = start(challenger: deck([ 7, 1 ], *filler(7).map { [ 5, 3 ] }), opponent: filler)
    state = state.with(remaining: state.remaining.merge(opponent: []))
    figure = rules.figures(state, :challenger).first
    after = rules.apply(state, shot(:challenger, 0, nil, nil))

    assert_equal [ 1, 7, 0, [ :exposed ] ], [ figure.chance, figure.damage, figure.riposte, figure.badges ]
    assert_equal [ 14, 22 ], [ after.lives[:opponent], after.lives[:challenger] ]
    assert_equal :challenger, after.shooter
  end

  test "a player with no card in hand skips the turn, and a skip is not a pass" do
    state = rules.apply(start(challenger: filler(1), opponent: filler(2)), shot(:challenger, 0, 0, 0))
    state = rules.apply(state, shot(:opponent, 1, nil, nil))

    assert_equal :opponent, state.shooter
    assert_equal({ challenger: 0, opponent: 0 }, state.passes)
  end

  test "the end by life: higher life wins, equal life is a draw" do
    first = rules.apply(start(challenger: filler(2), opponent: filler(1)), shot(:challenger, 0, 0, 0))
    after = rules.apply(first, shot(:challenger, 1, nil, nil))

    assert_equal [ :life, :challenger ], [ after.ending, after.winner ]
    drawn = rules.apply(first.with(lives: { challenger: 14, opponent: 19 }), shot(:challenger, 1, nil, nil))
    assert_equal [ :life, :draw ], [ drawn.ending, drawn.winner ]
  end

  test "a passed turn hands over and the third passed turn of a player loses, in a row or not" do
    state = start
    state = rules.apply(state, rules::Shot.pass(:challenger))
    assert_equal [ :opponent, 1 ], [ state.shooter, state.passes[:challenger] ]
    state = rules.apply(state, rules::Shot.pass(:opponent))
    state = rules.apply(state, shot(:challenger, 0, 0, 0))
    state = rules.apply(state, shot(:opponent, 1, 1, 0))
    state = rules.apply(state, rules::Shot.pass(:challenger))
    state = rules.apply(state, shot(:opponent, 2, 2, 0))
    after = rules.apply(state, rules::Shot.pass(:challenger))

    assert_equal [ :absence, :opponent ], [ after.ending, after.winner ]
  end

  test "an illegal shot is refused with its code" do
    state = start
    {
      not_your_move: shot(:opponent, 0, 0),
      card_not_in_hand: shot(:challenger, 4, 0),
      target_not_in_front: shot(:challenger, 0, 3),
      bad_roll: shot(:challenger, 0, 0, 800)
    }.each do |code, bad|
      assert_equal code, assert_raises(rules::IllegalShot) { rules.apply(state, bad) }.code
    end
  end

  test "absence and removal end the duel against the absent player" do
    after = rules.lose(start, :opponent, :removed)

    assert_equal [ :removed, :challenger ], [ after.ending, after.winner ]
  end

  test "random duels always end within bounds, replay to the same state, and a ko by a hit is a better-than-even shot or an exposed one" do
    random = Random.new(2)
    200.times do
      challenger = Array.new(8) { card(random.rand(1..10), random.rand(1..5)) }
      opponent = Array.new(8) { card(random.rand(1..10), random.rand(1..5)) }
      first = rules::ROLES.sample(random:)
      state = start_state = rules.start(first_shooter: first, challenger:, opponent:)
      shots = []
      until state.over?
        role = state.shooter
        pair = rules.figures(state, role).sample(random:)
        target_card = pair.target && state.card(rules.other(role), pair.target)
        roll = target_card && random.rand(rules.hit_range(state.card(role, pair.card), target_card))
        shots << shot(role, pair.card, pair.target, roll)
        state = rules.apply(state, shots.last)
        assert_operator state.lives.values.min, :>=, -10
        assert_operator pair.chance, :>, Rational(1, 2) if state.ending == :ko && pair.target
      end
      assert_operator shots.size, :<=, 16
      assert_equal state, rules.replay(start_state, shots)
    end
  end

  test "a late loss does not rewrite a finished duel, and a roll must be an integer" do
    over = rules.lose(start, :challenger, :absence)

    assert_equal :duel_over, assert_raises(rules::IllegalShot) { rules.lose(over, :opponent, :removed) }.code
    assert_equal :duel_over, assert_raises(rules::IllegalShot) { rules.apply(over, shot(:opponent, 0, 0, 0)) }.code
    assert_equal :bad_roll, assert_raises(rules::IllegalShot) { rules.apply(start, shot(:challenger, 0, 0, 1.5)) }.code
  end
end
