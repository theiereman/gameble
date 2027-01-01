require "test_helper"

class Game::DuelRulesV4Test < ActiveSupport::TestCase
  def rules = Game::DuelRules::V4

  def card(attack = 1, defence = 1, family: :rpg, rarity: :common, cost: 1, power: nil)
    rules::Card.new(family:, rarity:, cost:, attack:, defence:, power:)
  end

  def deck(*cards) = cards + Array.new(rules::DECK_SIZE - cards.size) { card(0, 1) }

  def start(challenger: deck, opponent: deck, mode: :live)
    rules.start(mode:, challenger:, opponent:, decks: rules::ROLES.index_with { (0...rules::DECK_SIZE).to_a })
  end

  def at(*pairs) = pairs.map { |card, slot| rules::Placement.new(card:, slot:) }

  def play(board, challenger: [], opponent: [])
    { challenger:, opponent: }.each { |role, placements| assert_nil rules.refusal(board, role, placements) if placements }
    rules.reveal(board, challenger:, opponent:)
  end

  def skip_turns(board, turns) = turns.times.reduce(board) { |played, _| play(played) }

  def without_deck(board, role) = board.with(sides: board.sides.merge(role => board.side(role).merge(deck: [])))

  def kinds(board, role) = board.turns.last.events.select { it.role == role }.map(&:kind)

  def assert_every_point_noted(turn)
    noted = turn.events.select { %i[points overflow bonus plan power upkeep].include?(it.kind) }
    scored = noted.group_by { it.kind == :overflow ? rules.other(it.role) : it.role }
    rules::ROLES.each { |role| assert_equal turn.gains.fetch(role), scored.fetch(role, []).sum(&:amount) }
  end

  test "each side starts with four cards in hand and the rest in its deck" do
    board = start

    assert_equal [ 0, 1, 2, 3 ], board.hand(:challenger)
    assert_equal (4..14).to_a, board.deck(:opponent)
    assert_equal [ nil ] * 5, board.slots(:challenger)
    assert_equal 2, board.energy
  end

  test "a deck holds fifteen cards" do
    assert_raises(ArgumentError) { start(challenger: deck.first(14)) }
  end

  test "a shorter pile runs dry sooner, and the cards left out of it do not count as fallen" do
    board = rules.start(mode: :practice, challenger: deck, opponent: deck, decks: rules::ROLES.index_with { (0...rules::DECK_SIZE).to_a }, pile: 1)
    dry = play(skip_turns(board, 1), challenger: at([ 0, 2 ]))

    assert_equal [ 4 ], board.deck(:challenger)
    assert_equal [ 80, 0 ], [ dry.goal, dry.cards_out(:challenger) ]
  end

  test "the centre opens first, then its neighbours, then the edges" do
    opened = (1..3).map { |turn| rules::SLOTS.select { rules.open?(it, turn) } }

    assert_equal [ [ 2 ], [ 1, 2, 3 ], [ 0, 1, 2, 3, 4 ] ], opened
  end

  test "energy grows by one a turn up to eight" do
    assert_equal [ 2, 3, 4, 5, 6, 7, 8, 8 ], (1..8).map { rules.energy(it) }
  end

  test "a placement is refused for a card not in hand, a closed or taken slot, or too much energy" do
    board = start(challenger: deck(card, card, card(cost: 3)))
    cases = {
      at([ 9, 2 ]) => :card_not_in_hand,
      at([ 0, 2 ], [ 0, 2 ]) => :card_not_in_hand,
      at([ 0, 1 ]) => :slot_closed,
      at([ 0, 2 ], [ 1, 2 ]) => :slot_taken,
      at([ 4, 2 ]) => :card_not_in_hand,
      at([ 0, 2 ]) => nil,
      [] => nil
    }

    cases.each { |placements, refusal| assert_equal [ refusal ], [ rules.refusal(board, :challenger, placements) ], placements.inspect }
    assert_equal :over_energy, rules.refusal(board, :challenger, at([ 2, 2 ]))
  end

  test "a card facing an empty slot scores its attack, and one facing a card wears it down" do
    board = play(start(challenger: deck(card(3, 2)), opponent: deck(card(1, 5))), challenger: at([ 0, 2 ]))

    assert_equal({ challenger: 3, opponent: 0 }, board.scores)

    board = play(skip_turns(board, 0), opponent: at([ 0, 2 ]))

    assert_equal({ challenger: 3, opponent: 0 }, board.scores)
    assert_equal 3, board.slots(:opponent)[2][:worn]
    assert_equal 1, board.slots(:challenger)[2][:worn]
  end

  test "an edge card strikes the slot one step toward the centre, and the card it strikes hits it back" do
    board = skip_turns(start(challenger: deck(card(4, 3)), opponent: deck(card(2, 9))), 2)
    board = play(board, challenger: at([ 0, 0 ]), opponent: at([ 0, 1 ]))

    assert_equal 4, board.slots(:opponent)[1][:worn]
    assert_equal 2, board.slots(:challenger)[0][:worn]
    assert_equal 2, board.scores.fetch(:opponent)
  end

  test "an edge card striking an empty slot scores and takes nothing back" do
    board = play(skip_turns(start(challenger: deck(card(4, 3))), 2), challenger: at([ 0, 4 ]))

    assert_equal [ 4, 0 ], [ board.scores.fetch(:challenger), board.slots(:challenger)[4][:worn] ]
  end

  test "damage beyond a card's defence scores" do
    board = play(start(challenger: deck(card(5, 1)), opponent: deck(card(0, 2))), challenger: at([ 0, 2 ]), opponent: at([ 0, 2 ]))

    assert_equal 3, board.scores.fetch(:challenger)
    assert_nil board.slots(:opponent)[2]
  end

  test "a lead of a hundred points wins" do
    giant = card(60, 60, cost: 2)
    board = play(start(challenger: deck(giant)), challenger: at([ 0, 2 ]))

    assert_not board.over?

    board = play(board)

    assert_equal [ :points, :challenger ], [ board.ending, board.result ]
  end

  test "the duel stops the moment the bar is full: the columns left, the powers of the turn's end and the draw never happen" do
    coaster = card(0, 9, family: :management, rarity: :legendary, power: :roller_coaster)
    board = skip_turns(start(challenger: deck(card(120, 9), card(7, 9), coaster), opponent: deck(card(50, 9))), 2)
    board = play(board, challenger: at([ 0, 1 ], [ 1, 2 ], [ 2, 4 ]), opponent: at([ 0, 3 ]))
    turn = board.turns.last

    assert_equal [ :points, :challenger, 2 ], [ board.ending, board.result, turn.struck ]
    assert_equal({ challenger: 120, opponent: 0 }, board.scores)
    assert_equal [ [ 1, :points ] ], turn.events.reject { it.kind == :power }.map { [ it.slot, it.kind ] }
    assert_equal 2, board.hand(:challenger).size
  end

  test "two cards striking in the same column both count before the bar is read" do
    board = play(start(challenger: deck(card(120, 9)), opponent: deck(card(50, 9))), challenger: at([ 0, 2 ]), opponent: at([ 0, 2 ]))

    assert_equal [ nil, { challenger: 111, opponent: 41 }, 5 ], [ board.ending, board.scores, board.turns.last.struck ]
  end

  test "a power that fills the bar ends the duel before any card strikes" do
    wonder = card(9, 9, family: :strategy, rarity: :legendary, power: :cultural_victory)
    board = start(challenger: deck(wonder))
    board = board.with(sides: board.sides.merge(challenger: board.side(:challenger).merge(score: 95)))
    board = play(board, challenger: at([ 0, 2 ]))

    assert_equal [ :points, :challenger, 0, 103 ], [ board.ending, board.result, board.turns.last.struck, board.scores.fetch(:challenger) ]
  end

  test "a duel still undecided at the turn limit goes to the leader" do
    board = skip_turns(play(start(challenger: deck(card(1, 99))), challenger: at([ 0, 2 ])), rules::TURN_LIMIT - 1)

    assert_equal [ :spent, :challenger ], [ board.ending, board.result ]
  end

  test "a replay stops where the duel ends, even with turns left over" do
    giant = card(60, 60, cost: 2)
    turns = [ { challenger: at([ 0, 2 ]), opponent: [] }, *[ { challenger: [], opponent: [] } ] * 4 ]

    assert_equal [ :points, 2 ], rules.replay(start(challenger: deck(giant)), turns).then { [ it.ending, it.revealed_turns ] }
  end

  def dry(board) = board.with(sides: rules::ROLES.index_with { board.side(it).merge(deck: []) })

  test "the lead that wins shrinks every turn once both decks are empty, down to its last step" do
    one_sided = play(without_deck(start, :challenger))
    board = dry(start)

    assert_equal [ 100, { challenger: 0, opponent: 0 } ], [ one_sided.goal, one_sided.scores ]
    assert_equal [ 90, 80, 70, 10, 10 ], [ 1, 2, 3, 9, 12 ].map { skip_turns(board, it).goal }
  end

  test "a lead the bar shrinks down to wins as the turn ends, and a bar already full shrinks no more" do
    { 89 => [ nil, 90 ], 90 => [ :points, 90 ], 101 => [ :points, 100 ] }.each do |lead, (ending, goal)|
      board = dry(start)
      board = play(board.with(sides: board.sides.merge(challenger: board.side(:challenger).merge(score: lead))))

      assert_equal [ ending, goal ], [ board.ending, board.goal ], lead
    end
  end

  test "endurance gives its card two life back every turn" do
    lasting = card(0, 9, family: :survival, rarity: :epic, power: :endurance)
    board = play(start(challenger: deck(lasting), opponent: deck(card(3, 9))), challenger: at([ 0, 2 ]), opponent: at([ 0, 2 ]))

    assert_equal [ 1, 2 ], [ board, play(board) ].map { it.slots(:challenger)[2][:worn] }
  end

  test "a full hand draws nothing from a deck that still holds cards" do
    board = skip_turns(start, 3)

    assert_equal [ 5, 10 ], [ board.hand(:challenger).size, board.deck(:challenger).size ]
  end

  test "two sides that run out of cards end the duel on the lead" do
    board = start(challenger: deck(card(3, 2)), opponent: deck(card(2, 2)))
    sides = rules::ROLES.index_with { board.side(it).merge(deck: [], hand: [ 0 ]) }
    board = play(board.with(sides:), challenger: at([ 0, 2 ]), opponent: at([ 0, 2 ]))

    assert_equal [ :spent, :challenger ], [ board.ending, board.result ]
    assert_equal({ challenger: 1, opponent: 0 }, board.scores)
  end

  def last_cards(challenger:, opponent:)
    board = start(challenger: deck(challenger), opponent: deck(opponent))
    board = board.with(sides: rules::ROLES.index_with { board.side(it).merge(deck: [], hand: [ 0 ]) })
    play(board, challenger: at([ 0, 2 ]), opponent: at([ 0, 2 ]))
  end

  test "once neither side has a card left, the duel ends at once on the score its last turns lead to" do
    { 0 => [ :spent, :draw, 0, 10 ], 2 => [ :points, :challenger, 16, 10 ], 10 => [ :points, :challenger, 50, 50 ] }.each do |attack, (ending, result, lead, goal)|
      board = last_cards(challenger: card(attack, 99), opponent: card(0, attack))

      assert_equal [ ending, result, 1, lead, goal ], [ board.ending, board.result, board.revealed_turns, board.lead(:challenger), board.goal ]
    end
  end

  test "a card still to come back to a hand keeps the duel going" do
    board = last_cards(challenger: card(0, 2, rarity: :epic, power: :death_loop), opponent: card(1, 99))

    assert_nil board.ending
    assert_equal [ 0 ], play(board).hand(:challenger)
  end

  test "a family's synergy grows with its cards in play, and a legendary counts twice" do
    shooter = card(1, 9, family: :fps)
    legend = card(1, 9, family: :fps, rarity: :legendary)
    board = skip_turns(start(challenger: deck(shooter, shooter, legend)), 2)
    board = play(board, challenger: at([ 0, 1 ], [ 1, 2 ], [ 2, 3 ]))

    assert_equal 3 * 3, board.scores.fetch(:challenger)

    counts = Game::DuelRules::V4::Families.counts(board.slots(:challenger), ->(unit) { board.unit_card(:challenger, unit) })

    assert_equal 4, counts.fetch(:fps)
  end

  test "a falling survival card returns under its deck once and scores" do
    survivor = card(0, 1, family: :survival)
    board = skip_turns(start(challenger: deck(*[ survivor ] * 4), opponent: deck(card(1, 9))), 2)
    board = play(board, challenger: at([ 0, 2 ], [ 1, 1 ], [ 2, 3 ], [ 3, 0 ]), opponent: at([ 0, 2 ]))

    bonus = board.turns.last.events.find { it.kind == :bonus }

    assert_equal rules::Families.synergy(:survival).values.first, board.scores.fetch(:challenger)
    assert_equal [ 2, 2 ], [ bonus.slot, bonus.by ]
    assert_equal 0, board.deck(:challenger).last
  end

  test "a power is noted before what it does, each effect pointing back at it" do
    squad = card(2, 2, rarity: :epic, power: :squad)
    board = play(skip_turns(start(challenger: deck(squad)), 1), challenger: at([ 0, 2 ]))
    events = board.turns.last.events
    power = events.index { it.kind == :power }

    assert_equal [ :power, :summon, :summon ], events[power, 3].map(&:kind)
    assert_equal [ power ] * 3, events[power, 3].map(&:cause)
    assert_nil events.find { it.kind == :points }.cause
  end

  test "a power acting each turn is noted as upkeep with the points it scored" do
    coaster = card(0, 5, family: :management, rarity: :legendary, power: :roller_coaster)
    board = play(start(challenger: deck(coaster)), challenger: at([ 0, 2 ]))

    upkeep = board.turns.last.events.find { it.kind == :upkeep }
    assert_equal [ 2, 2 ], [ upkeep.slot, upkeep.amount ]
  end

  test "each strike is noted as its own hit, and what went past the defence on the card it struck" do
    board = skip_turns(start(challenger: deck(card(2, 9), card(3, 9)), opponent: deck(card(0, 4))), 2)
    board = play(board, challenger: at([ 0, 0 ], [ 1, 1 ]), opponent: at([ 0, 1 ]))
    events = board.turns.last.events

    assert_equal [ [ 0, 2 ], [ 1, 3 ] ], events.select { it.kind == :hit }.map { [ it.by, it.amount ] }
    assert_equal [ [ :opponent, 1, 1, 1 ] ], events.select { it.kind == :overflow }.map { [ it.role, it.slot, it.by, it.amount ] }
    assert_equal 1, events.find { it.kind == :out }.by
  end

  test "a card felled by an earlier column neither strikes nor stands in the way of the next strike" do
    board = skip_turns(start(challenger: deck(card(4, 3), card(5, 9)), opponent: deck(card(3, 4))), 2)
    board = play(board, challenger: at([ 0, 0 ], [ 1, 1 ]), opponent: at([ 0, 1 ]))

    assert_equal({ challenger: 5, opponent: 0 }, board.scores)
    assert_equal 0, board.slots(:challenger)[1][:worn]
  end

  test "two cards facing each other strike at once, even when both fall" do
    board = play(start(challenger: deck(card(3, 2)), opponent: deck(card(2, 3))), challenger: at([ 0, 2 ]), opponent: at([ 0, 2 ]))

    assert_equal [ nil, nil ], rules::ROLES.map { board.slots(it)[2] }
  end

  test "a card felled this turn does not act as the turn ends" do
    coaster = card(0, 1, family: :management, rarity: :legendary, power: :roller_coaster)
    board = play(start(challenger: deck(coaster), opponent: deck(card(1, 9))), challenger: at([ 0, 2 ]), opponent: at([ 0, 2 ]))

    assert_equal 0, board.scores.fetch(:challenger)
  end

  test "a card that loses the family holding it up to a power falls with it, before it can strike" do
    held = card(2, 0)
    breach = card(0, 9, family: :fps, rarity: :epic, power: :breach)
    board = skip_turns(start(challenger: deck(held, card(0, 2), card(0, 9)), opponent: deck(breach)), 1)
    board = play(board, challenger: at([ 0, 1 ], [ 1, 2 ], [ 2, 3 ]), opponent: at([ 0, 2 ]))

    assert_equal({ challenger: 0, opponent: 0 }, board.scores)
    assert_equal [ 3 ], rules::SLOTS.select { board.slots(:challenger)[it] }
  end

  test "a card's stand is what it showed before the strikes, and says what each power changed" do
    puppeteer = card(0, 3, rarity: :epic, power: :puppeteer)
    board = skip_turns(start(challenger: deck(puppeteer, card(0, 4)), opponent: deck(card(1, 9))), 1)
    board = play(board, challenger: at([ 0, 1 ], [ 1, 2 ]), opponent: at([ 0, 2 ]))
    stand = board.turns.last.stands.of(:challenger)[2]

    assert_equal [ 0, 4, 4 ], [ stand.attack, stand.defence, stand.full ]
    assert_equal [ { cause: 0, attack: 0, defence: 2, full: 2 } ], stand.shifts.map(&:to_h)
    assert_equal({ attack: 0, defence: 5, full: 6 }, rules.standing(board, :challenger)[2])
  end

  test "powers summon, revive, strike twice, fill the board and return to hand" do
    powered = ->(power, attack: 2, defence: 2) { card(attack, defence, rarity: :epic, power:) }
    cases = {
      squad: ->(board) { assert_equal [ 1, 2, 3 ], rules::SLOTS.select { board.slots(:challenger)[it] } },
      horde: ->(board) { assert_equal 3, board.slots(:challenger).compact.size },
      dash: ->(board) { assert_equal 4, board.scores.fetch(:challenger) }
    }
    cases.each do |power, check|
      board = skip_turns(start(challenger: deck(powered.call(power))), 1)
      check.call(play(board, challenger: at([ 0, 2 ])))
    end

    board = play(start(challenger: deck(powered.call(:second_life, attack: 0, defence: 1)), opponent: deck(card(1, 9))),
      challenger: at([ 0, 2 ]), opponent: at([ 0, 2 ]))

    assert_includes kinds(board, :challenger), :revive
    assert_equal 0, board.slots(:challenger)[2][:worn]

    board = play(start(challenger: deck(powered.call(:death_loop, attack: 0, defence: 1)), opponent: deck(card(1, 9))),
      challenger: at([ 0, 2 ]), opponent: at([ 0, 2 ]))

    assert_includes board.hand(:challenger), 0
  end

  test "two turns in a row without placing lose a live duel" do
    board = rules.reveal(start, challenger: nil, opponent: [])
    board = rules.reveal(board, challenger: nil, opponent: [])

    assert_equal [ :absence, :opponent ], [ board.ending, board.result ]
  end

  test "the bot only plays placements the rules accept" do
    random = Random.new(3)
    entries = Game::DuelRules::V4::Pool.entries
    board = rules.start(mode: :practice, **rules::ROLES.index_with { entries.sample(15, random:).map(&:to_card) },
      decks: rules::ROLES.index_with { (0...15).to_a.shuffle(random:) })
    until board.over?
      placements = rules::ROLES.index_with { Game::ArenaPlanner.new(board:, role: it, random:).placements }
      placements.each { |role, placed| assert_nil rules.refusal(board, role, placed) }
      board = rules.reveal(board, **placements)
      assert_every_point_noted(board.turns.last)
    end

    assert_includes rules::ENDINGS, board.ending
  end

  test "the pool holds 150 games, 25 a family in a rarity pyramid, with a power on every epic and legendary" do
    entries = Game::DuelRules::V4::Pool.entries

    assert_equal 150, entries.map(&:appid).uniq.size
    rules::FAMILIES.each do |family|
      tally = entries.select { it.family == family }.map(&:rarity).tally

      assert_equal({ common: 10, uncommon: 7, rare: 4, epic: 3, legendary: 1 }, tally.sort_by { rules::RARITIES.index(it.first) }.to_h)
    end
    assert_equal Game::DuelRules::V4::Powers::KEYS.sort, entries.filter_map(&:power).sort
    assert(entries.all? { (it.power.nil?) == %i[common uncommon rare].include?(it.rarity) })
  end

  test "a card that only stood by its family's defence falls with it, one after the other" do
    worn = [ 3, 2, 1, 0 ]
    units = worn.each_with_index.map { |hits, index| { card: index, token: nil, worn: hits, since: 1, attack_bonus: 0, defence_bonus: 0, revived: 0 } }
    board = start(challenger: deck(*Array.new(4) { card(0, 1) }))
    board = board.with(sides: board.sides.merge(challenger: board.side(:challenger).merge(slots: units + [ nil ], hand: [])))

    assert_equal [ nil, nil, nil, 3, nil ], play(board).slots(:challenger).map { it && it[:card] }
  end
end
