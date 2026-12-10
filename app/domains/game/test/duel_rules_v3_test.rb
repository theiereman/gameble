require "test_helper"

class Game::DuelRulesV3Test < ActiveSupport::TestCase
  CASES = JSON.parse(File.read(Rails.root.join("test/fixtures/files/lanes_duel_cases.json"))).freeze

  def rules = Game::DuelRules::V3

  def card(attack, defence) = rules::Card.new(attack:, defence:)

  def filler(count = 8) = Array.new(count) { card(1, 1) }

  def deck(*pairs) = pairs.map { card(*it) } + filler(8 - pairs.size)

  def at(*pairs) = pairs.map { |card, lane| rules::Placement.new(card:, lane:) }

  def start(mode: :live, challenger: filler, opponent: filler) = rules.start(mode:, challenger:, opponent:)

  def cards_of(json) = json.map { card(it.fetch("attack"), it.fetch("defence")) }

  def placement_of(json) = json&.then { at(*it.map { [ it.fetch("card"), it.fetch("lane") ] }) }

  def wear_of(wears) = wears.map { { "card" => it.card, "before" => it.before, "after" => it.after } }

  def by_role(hash) = hash.transform_keys(&:to_s)

  def drawn_in_order(board, role) = rules.hand(board, role, (0...board.cards.fetch(role).size).to_a)

  def refused(board, hand, role, placement)
    rules.refusal(board, hand, role, placement).tap { assert_includes [ nil, *rules::REFUSALS ], it }
  end

  def play(board, **seats)
    rules.reveal(board, **rules::ROLES.index_with { |role| legal_placement(board, role, seats.fetch(role, :first)) })
  end

  def legal_placement(board, role, seat)
    return if seat.nil?

    hand = drawn_in_order(board, role)
    placement = seat == :first ? at([ hand.first, board.revealed_turns % rules::LANES.count + 1 ]) : seat
    placement.tap { assert_nil refused(board, hand, role, it), "the #{role}'s placement of turn #{board.turn} is legal" }
  end

  def replay_legally(board, reveals) = reveals.reduce(board) { |played, seats| play(played, **seats) }

  test "the values are the shared fixture's" do
    values = CASES.fetch("values")

    assert_equal values.fetch("version"), rules::VERSION
    assert_equal values.fetch("roles"), rules::ROLES.map(&:to_s)
    assert_equal values.fetch("lanes"), rules::LANES.count
    assert_equal values.fetch("turns"), rules::TURNS
    assert_equal values.fetch("hand"), rules::HAND
    assert_equal values.fetch("most_cards_a_turn"), rules::MOST_CARDS_A_TURN
    assert_equal values.fetch("lane_places"), rules::LANE_PLACES
    assert_equal values.fetch("deck_sizes").values_at("min", "max"), rules::DECK_SIZES.minmax
    assert_equal values.fetch("deck_budget"), rules.deck_budget
    assert_equal values.fetch("turn_budgets"), (1..rules::TURNS).map { rules.turn_budget(it) }
    assert_equal values.fetch("defence_prices"), rules::DEFENCE_PRICES
    assert_equal values.fetch("defence_weight"), rules::DEFENCE_WEIGHT
    assert_equal values.fetch("empty_turns_that_lose"), rules::EMPTY_TURNS_THAT_LOSE.to_h { |mode, rule| [ mode.to_s, by_role(rule.to_h) ] }
    assert_equal values.fetch("endings"), rules::ENDINGS.map(&:to_s)
    assert_equal values.fetch("refusals"), rules::REFUSALS.map(&:to_s)
  end

  test "a card costs its ATQ plus the price of its DEF, for every ATQ and DEF" do
    prices = CASES.fetch("prices")

    assert_equal 50, prices.size
    prices.each { assert_equal it.fetch("cost"), rules.cost(it.fetch("attack"), it.fetch("defence")), it.inspect }
    assert_equal 11, card(7, 3).cost
    assert_equal 6, card(3, 3).play_defence
  end

  test "a DEF outside 1 to 5 and a turn outside 1 to 4 have no price" do
    [ 0, 6 ].each { |defence| assert_raises(IndexError) { rules.cost(5, defence) } }
    [ 0, 5 ].each { |turn| assert_raises(IndexError) { rules.turn_budget(turn) } }
  end

  CASES.fetch("turns").each do |example|
    test "worked turn: #{example.fetch("name")}" do
      board = start(challenger: cards_of(example.fetch("challenger")), opponent: cards_of(example.fetch("opponent")))
      board = replay_legally(board, example.fetch("reveals").map { |reveal| rules::ROLES.index_with { placement_of(reveal.fetch("placements").fetch(it.to_s)) } })

      board.turns.zip(example.fetch("reveals")).each do |turn, reveal|
        turn.lanes.zip(reveal.fetch("lanes")).each.with_index(1) do |(strike, expected), lane|
          where = "turn #{turn.number} lane #{lane}"
          assert_equal expected.fetch("attack"), by_role(strike.attack), "#{where} ATQ"
          assert_equal expected.fetch("defence"), by_role(strike.defence), "#{where} DEF"
          assert_equal expected.fetch("dealt"), by_role(strike.dealt), "#{where} dealt"
          assert_equal expected.fetch("wear"), by_role(strike.wear.transform_values { wear_of(it) }), "#{where} wear"
        end
      end
      assert_equal example.fetch("reveals").size, board.revealed_turns
      assert_equal example.fetch("scores"), by_role(board.scores)
      assert_equal example.fetch("cards_out"), by_role(board.out)
      assert_equal example.fetch("empty_turns"), by_role(board.empty_turns)
      rules::ROLES.each { |role| assert_equal example.fetch("cards_out").fetch(role.to_s).size, board.cards_out(role) }
    end
  end

  CASES.fetch("refusals").each do |example|
    test "refusal: #{example.fetch("name")}" do
      board = start(challenger: cards_of(example.fetch("challenger")), opponent: cards_of(example.fetch("opponent")))
      board = replay_legally(board, example.fetch("placements").map { |seats| rules::ROLES.index_with { placement_of(seats.fetch(it.to_s)) } })

      assert_equal example.fetch("turn"), board.turn
      assert_equal example.fetch("lanes"), board.lanes.fetch(:challenger)
      assert_equal example.fetch("hand"), drawn_in_order(board, :challenger)
      refusal = refused(board, example.fetch("hand"), :challenger, placement_of(example.fetch("placement")))
      example.fetch("refusal").then { it ? assert_equal(it, refusal.to_s) : assert_nil(refusal) }
    end
  end

  test "a legal turn is refused nothing" do
    board = start(challenger: deck([ 9, 1 ], [ 5, 2 ], [ 1, 1 ], [ 2, 1 ]))
    hand = drawn_in_order(board, :challenger)

    assert_nil refused(board, hand, :challenger, at([ 0, 1 ]))
    assert_nil refused(board, hand, :challenger, at([ 0, 1 ], [ 1, 1 ], [ 2, 1 ]))
    assert_nil refused(board, hand, :challenger, at([ 0, 1 ], [ 1, 2 ], [ 3, 3 ]))
  end

  test "each refusal has its code, checked in order" do
    board = start(challenger: deck([ 10, 5 ], [ 9, 4 ], [ 1, 1 ], [ 1, 1 ]))
    hand = [ 0, 1, 2, 3 ]

    assert_equal :no_card, refused(board, hand, :challenger, [])
    assert_equal :too_many_cards, refused(board, hand, :challenger, at([ 0, 1 ], [ 1, 1 ], [ 2, 1 ], [ 3, 1 ]))
    assert_equal :too_many_cards, refused(board, hand, :challenger, at([ 0, 1 ], [ 1, 1 ], [ 2, 2 ], [ 7, 3 ])), "the count before the hand"
    assert_equal :card_not_in_hand, refused(board, hand, :challenger, at([ 4, 1 ]))
    assert_equal :card_not_in_hand, refused(board, hand, :challenger, at([ 2, 1 ], [ 2, 2 ]))
    assert_equal :card_not_in_hand, refused(board, hand, :challenger, at([ nil, 1 ]))
    assert_equal :lane_full, refused(board, hand, :challenger, at([ 2, 0 ]))
    assert_equal :lane_full, refused(board, hand, :challenger, at([ 2, 4 ]))
    assert_equal :lane_full, refused(board, hand, :challenger, at([ 2, nil ]))
    assert_equal :over_turn_budget, refused(board, hand, :challenger, at([ 0, 1 ], [ 1, 2 ]))
    assert_equal :card_not_in_hand, refused(board, hand, :challenger, at([ 0, 9 ], [ 7, 1 ], [ 1, 2 ])), "the hand before the lane"
    assert_equal :lane_full, refused(board, hand, :challenger, at([ 0, 9 ], [ 1, 2 ])), "the lane before the budget"
  end

  test "a placement costing 21 is over the budget of turn 1 and within that of turn 3" do
    first = start(challenger: deck([ 1, 5 ], [ 1, 5 ], [ 1, 5 ]))
    dear = at([ 0, 1 ], [ 1, 2 ], [ 2, 3 ])
    third = replay_legally(first, [ { challenger: at([ 3, 1 ]) }, { challenger: at([ 4, 2 ]) } ])

    assert_equal [ 20, 21 ], [ first.budget, third.budget ]
    assert_equal [ 0, 1, 2, 5 ], drawn_in_order(third, :challenger)
    assert_equal :over_turn_budget, refused(first, drawn_in_order(first, :challenger), :challenger, dear)
    assert_nil refused(third, drawn_in_order(third, :challenger), :challenger, dear)
  end

  test "a lane holding 3 cards of a side refuses a fourth, and a turn cannot fill a lane past 3" do
    board = play(start(challenger: deck([ 1, 4 ], [ 1, 4 ], [ 1, 4 ])), challenger: at([ 0, 2 ], [ 1, 2 ], [ 2, 2 ]))
    hand = drawn_in_order(board, :challenger)

    assert_equal [ 0, 1, 2 ], board.lane(:challenger, 2)
    assert_equal :lane_full, refused(board, hand, :challenger, at([ 3, 2 ]))
    assert_nil refused(board, hand, :challenger, at([ 3, 1 ], [ 4, 1 ], [ 5, 1 ]))

    one = play(start, challenger: at([ 0, 3 ]))
    assert_equal :lane_full, refused(one, [ 1, 2, 3, 4 ], :challenger, at([ 1, 3 ], [ 2, 3 ], [ 3, 3 ]))
    assert_nil refused(one, [ 1, 2, 3, 4 ], :challenger, at([ 1, 3 ], [ 2, 3 ]))
  end

  test "room depends on a lane with a place and a hand card within the turn's budget" do
    board = start(challenger: deck([ 15, 5 ], [ 15, 5 ], [ 1, 1 ]))

    assert rules.room?(board, [ 0, 1, 2 ], :challenger)
    assert_not rules.room?(board, [ 0, 1 ], :challenger), "no hand card costs 20 or less"
    assert_nil refused(board, [ 0, 1 ], :challenger, [])
    assert_not rules.room?(board, [], :challenger), "an empty hand has no room"
    assert_nil refused(board, [], :challenger, [])

    full = start(challenger: filler(12)).then { it.with(lanes: it.lanes.merge(challenger: [ [ 0, 1, 2 ], [ 3, 4, 5 ], [ 6, 7, 8 ] ])) }
    assert_not rules.room?(full, [ 9, 10, 11 ], :challenger), "all three lanes hold 3"
    assert_nil refused(full, [ 9, 10, 11 ], :challenger, [])
  end

  test "a placement of no card from a seat with no room adds nothing and is not an empty turn" do
    filled = [ at([ 0, 1 ], [ 1, 2 ], [ 2, 3 ]), at([ 3, 1 ], [ 4, 2 ], [ 5, 3 ]), at([ 6, 1 ], [ 7, 2 ], [ 8, 3 ]) ]
    board = replay_legally(start(challenger: Array.new(12) { card(1, 2) }), filled.map { { challenger: it } })
    lanes = board.lanes.fetch(:challenger)

    board = play(board, challenger: [])

    assert_equal [], board.turns.last.placements.fetch(:challenger)
    assert_equal lanes.flatten - board.out.fetch(:challenger), board.lanes.fetch(:challenger).flatten
    assert_equal (0..8).to_a, board.placed(:challenger)
    assert_equal [], board.empty_turns.fetch(:challenger)
    assert_equal :points, board.ending
  end

  test "an empty turn is struck like any other and noted for its seat" do
    board = play(start(opponent: deck([ 6, 1 ])), challenger: nil, opponent: at([ 0, 1 ]))

    assert_equal({ challenger: [ 1 ], opponent: [] }, board.empty_turns)
    assert_equal({ challenger: 0, opponent: 6 }, board.scores)
    assert_nil board.turns.first.placements.fetch(:challenger)
    assert_not board.over?
  end

  test "a live or practice seat loses at its second empty turn in a row, whatever the scores" do
    %i[live practice].each do |mode|
      board = play(start(mode:, challenger: deck([ 9, 1 ])), challenger: at([ 0, 1 ]), opponent: nil)
      board = play(board, opponent: nil)

      assert_equal [ :absence, :challenger ], [ board.ending, board.result ], mode
      assert_equal 2, board.revealed_turns
    end
  end

  test "a live seat whose empty turns are not in a row plays on" do
    board = [ nil, :first, nil, :first ].reduce(start) { |played, opponent| play(played, opponent:) }

    assert_equal [ 1, 3 ], board.empty_turns.fetch(:opponent)
    assert_equal [ 4, :points ], [ board.revealed_turns, board.ending ]
  end

  test "a deferred seat loses at its second empty turn of the duel" do
    board = play(play(start(mode: :deferred), opponent: nil))
    assert_not board.over?

    board = play(board, opponent: nil)
    assert_equal [ :absence, :challenger ], [ board.ending, board.result ]
    assert_equal 3, board.revealed_turns
  end

  test "both seats losing on empty turns in one reveal is a draw by absence" do
    board = play(start(opponent: deck([ 9, 1 ])), opponent: at([ 0, 1 ]))
    board = play(play(board, challenger: nil, opponent: nil), challenger: nil, opponent: nil)

    assert_equal [ :absence, :draw ], [ board.ending, board.result ]
    assert_equal({ challenger: 0, opponent: 7 + 9 + 9 }, board.scores)
  end

  test "a losing empty turn at turn 4 ends the duel by absence, not on points" do
    board = play(play(start(challenger: deck([ 9, 1 ])), challenger: at([ 0, 1 ])))
    board = play(play(board, challenger: nil), challenger: nil)

    assert_equal 4, board.revealed_turns
    assert_operator board.scores.fetch(:challenger), :>, board.scores.fetch(:opponent)
    assert_equal [ :absence, :opponent ], [ board.ending, board.result ]
  end

  test "after turn 4 the higher score wins, and equal scores are a draw" do
    strikers = Array.new(8) { card(3, 1) }
    led = 4.times.reduce(start(opponent: strikers)) { |played| play(played) }
    tied = 4.times.reduce(start(challenger: strikers, opponent: strikers)) { |played| play(played) }

    assert_equal [ :points, :opponent ], [ led.ending, led.result ]
    assert_equal({ challenger: 0, opponent: 1 + (3 + 1) + (3 + 3 + 1) + (4 + 3 + 3) }, led.scores)
    assert_equal [ :points, :draw ], [ tied.ending, tied.result ]
    assert_equal({ challenger: 4, opponent: 4 }, tied.scores)
    assert_nil tied.budget
  end

  test "a removed or absent seat loses with the scores unchanged, and both absent seats draw" do
    board = play(start(challenger: deck([ 9, 1 ])), challenger: at([ 0, 1 ]))

    removed = rules.lose(board, :challenger, :removed)
    absent = rules.lose(board, [ :opponent ], :absence)
    both = rules.lose(board, %i[challenger opponent], :absence)

    assert_equal [ :removed, :opponent, board.scores ], [ removed.ending, removed.result, removed.scores ]
    assert_equal [ :absence, :challenger ], [ absent.ending, absent.result ]
    assert_equal [ :absence, :draw, board.scores ], [ both.ending, both.result, both.scores ]
    assert_raises(rules::DuelOver) { rules.lose(removed, :opponent, :absence) }
  end

  test "a duel is lost only by its own seats and by absence or removal" do
    board = start

    assert_raises(ArgumentError) { rules.lose(board, :challenger, :points) }
    [ "challenger", :referee, [], %i[challenger challenger], [ :opponent, "challenger" ], nil ].each do |roles|
      assert_raises(ArgumentError, roles.inspect) { rules.lose(board, roles, :removed) }
    end
  end

  test "a finished board refuses to reveal or to judge a placement" do
    board = rules.lose(start, :challenger, :removed)

    assert_raises(rules::DuelOver) { rules.reveal(board, challenger: nil, opponent: nil) }
    assert_raises(rules::DuelOver) { rules.refusal(board, [ 0 ], :challenger, at([ 0, 1 ])) }
    assert_not rules.room?(board, [ 0 ], :challenger)
  end

  test "a deck outside 8 to 12 cards or an unknown mode does not start" do
    assert_raises(ArgumentError) { start(challenger: filler(7)) }
    assert_raises(ArgumentError) { start(opponent: filler(13)) }
    assert_raises(ArgumentError) { start(mode: :ranked) }
    assert_equal 12, start(challenger: filler(12)).cards.fetch(:challenger).size
  end

  test "the hand is the first 4 of the draw order not yet placed, refilled after a reveal" do
    order = [ 5, 2, 7, 0, 1, 3, 4, 6 ]
    board = start

    assert_equal [ 5, 2, 7, 0 ], rules.hand(board, :challenger, order)
    board = play(board, challenger: at([ 2, 1 ], [ 0, 2 ]))
    assert_equal [ 5, 7, 1, 3 ], rules.hand(board, :challenger, order)
    assert_equal [ 2, 0 ], board.placed(:challenger)
  end

  test "a board is a deeply frozen value" do
    board = play(start, opponent: nil)

    assert board.frozen?
    assert board.lanes.fetch(:challenger).first.frozen?
    assert board.wear.fetch(:opponent).frozen?
    assert board.turns.first.lanes.first.wear.fetch(:challenger).frozen?
  end

  test "random legal duels last 4 turns and keep every lane legal" do
    220.times do |seed|
      random = Random.new(seed)
      orders = rules::ROLES.index_with { nil }
      board = start(**rules::ROLES.index_with { |role| random_deck(random).tap { orders[role] = (0...it.size).to_a.shuffle(random:) } })

      until board.over?
        turn = rules::ROLES.index_with do |role|
          hand = rules.hand(board, role, orders.fetch(role))
          placement = random_placement(random, board, hand, role)
          assert_nil refused(board, hand, role, placement), "seed #{seed} turn #{board.turn} #{role}"
          assert_equal rules.room?(board, hand, role), placement.any?, "seed #{seed}: a card is placed exactly when there is room"
          placement
        end
        board = rules.reveal(board, **turn)
        assert_legal(board, seed)
      end

      assert_equal [ 4, :points ], [ board.revealed_turns, board.ending ], "seed #{seed}"
      scores = board.scores
      assert_equal scores.fetch(:challenger) == scores.fetch(:opponent) ? :draw : scores.max_by(&:last).first, board.result
    end
  end

  test "a duel's stored placements replay twice to equal boards" do
    random = Random.new(4242)
    orders = {}
    first = start(**rules::ROLES.index_with { |role| random_deck(random).tap { orders[role] = (0...it.size).to_a.shuffle(random:) } })
    played = first
    turns = []
    until played.over?
      turn = rules::ROLES.index_with { |role| random_placement(random, played, rules.hand(played, role, orders.fetch(role)), role) }
      turns << turn
      played = rules.reveal(played, **turn)
    end

    once = rules.replay(first, turns)
    twice = rules.replay(first, turns)

    assert_equal once, twice
    assert_equal played, once
    assert_equal [ once.scores, once.result ], [ twice.scores, twice.result ]
  end

  private

  def random_deck(random)
    size = random.rand(rules::DECK_SIZES)
    spent = 0
    Array.new(size) do |index|
      budget_left = rules::DECK_BUDGET - spent - rules.cost(1, 1) * (size - index - 1)
      drawn = loop do
        candidate = card(random.rand(1..10), random.rand(1..5))
        break candidate if candidate.cost <= budget_left
      end
      spent += drawn.cost
      drawn
    end
  end

  def random_placement(random, board, hand, role)
    spent = 0
    hand.shuffle(random:).each_with_object([]) do |index, placement|
      cost = board.card(role, index).cost
      next if placement.size >= rules::MOST_CARDS_A_TURN || spent + cost > board.budget

      lane = rules::LANES.select { |number| board.lane(role, number).size + placement.count { it.lane == number } < rules::LANE_PLACES }.sample(random:)
      next unless lane

      spent += cost
      placement << rules::Placement.new(card: index, lane:)
    end
  end

  def assert_legal(board, seed)
    rules::ROLES.each do |role|
      rules::LANES.each do |number|
        lane = board.lane(role, number)
        assert_operator lane.size, :<=, rules::LANE_PLACES
        lane.each { assert_operator board.defence_left(role, it), :>, 0, "seed #{seed}: a card left in a lane has DEF left" }
      end
      board.wear.fetch(role).each do |index, wear|
        assert_operator wear, :<=, board.card(role, index).play_defence, "seed #{seed}: no card loses more DEF than it has"
      end
      board.out.fetch(role).each { assert_equal 0, board.defence_left(role, it) }
    end
  end
end
