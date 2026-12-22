require "test_helper"
require_relative "support/lanes_duels"
require "support/duels"
require "support/holdings"

class Game::LanesDuelViewTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels
  include Duels
  include Holdings

  ORDER = [ 0, 1, 2, 3, 4, 5, 6, 7 ].freeze
  OTHER_ORDER = [ 0, 7, 5, 2, 6, 1, 4, 3 ].freeze

  setup do
    travel_to Time.zone.now.change(usec: 0)
    befriended_with_decks
  end

  def started(deferred: false) = rig(duel_of(:lanes, deferred:))

  def rig(duel)
    { challenger: [ 6, 1 ], opponent: [ 1, 3 ] }.each do |role, (attack, defence)|
      duel[:"#{role}_cards"] = duel.snapshot(role).map { it.merge(attack:, defence:) }
    end
    duel.challenger_draw_order = ORDER
    duel.opponent_draw_order = OTHER_ORDER
    duel.save!
    duel.seats.each { it.update!(present_until: 30.seconds.from_now) }
    Game::Duel.find(duel.id)
  end

  def seat(duel, role) = Game::DuelSeat.find_by!(duel_id: duel.id, role: role.to_s)

  def view(duel, role, locale: nil)
    current = Game::Duel.find(duel.id)
    (current.started? ? Game::LanesDuelView : Game::ChallengeView).for(current, seat(duel, role), locale:)
  end

  def commit(duel, role, *cards)
    duel.reload
    rows = cards.empty? ? [ [ nil, nil ] ] : cards
    rows.each.with_index(1) do |(card_index, lane), position|
      Game::DuelPlacement.create!(duel:, turn: duel.revealed_turns + 1, role: role.to_s, position:, card_index:, lane:)
    end
    duel.update!(move_number: duel.move_number + 1)
  end

  def reveal(duel)
    duel.reload.update!(revealed_turns: duel.revealed_turns + 1)
    board = Game::Duel.find(duel.id).revealed_board
    duel.update!(challenger_score: board.scores[:challenger], opponent_score: board.scores[:opponent],
      challenger_cards_out: board.cards_out(:challenger), opponent_cards_out: board.cards_out(:opponent))
  end

  def finish(duel, ending:, result:)
    Game::Duel.where(id: duel.id).update_all(state: "finished", ending:, result:, ended_at: Time.current, move_deadline_at: nil)
    Game::DuelSeat.where(duel_id: duel.id).update_all(status: "left")
  end

  def plain(value)
    case value
    when Data then value.to_h.transform_values { plain(it) }
    when Hash then value.transform_values { plain(it) }
    when Array then value.map { plain(it) }
    else value
    end
  end

  def keys_of(value)
    case value
    when Hash then value.keys.map(&:to_s) + value.values.flat_map { keys_of(it) }
    when Array then value.flat_map { keys_of(it) }
    else []
    end
  end

  def assert_nothing_hidden(duel)
    %i[challenger opponent].each do |role|
      seen = plain(view(duel, role, locale: :en))
      assert_no_draw_order(seen.to_json, duel)
      assert_empty keys_of(seen) & %w[card_season_id duel_id player_id]
      assert_not_includes seen.to_json, "Lea deck"
      assert_not_includes seen.to_s, seat(duel, other(role)).stream_key
    end
  end

  def other(role) = role == :challenger ? :opponent : :challenger

  test "an invited seat sees the challenger's snapshot by cost, then title, then card, with no deck name" do
    duel = challenge_of(:lanes)
    values = [ [ 1, 5 ], [ 7, 1 ], [ 4, 2 ], [ 6, 1 ], [ 2, 4 ], [ 5, 2 ], [ 3, 3 ], [ 1, 1 ] ]
    duel.update!(challenger_cards: duel.snapshot(:challenger).zip(values).map { |card, (attack, defence)| card.merge(attack:, defence:) })

    theirs = view(duel, :opponent, locale: :en).theirs

    keys = theirs.map { [ Game::DuelRules.for(duel.rules_version).cost(it.attack, it.defence), it.card.title, it.card.id ] }
    assert_equal keys.sort, keys
    assert_equal 8, theirs.size
    assert_equal [ nil ], theirs.map { it.card.card_id }.uniq
    assert_not_includes plain(theirs).to_s, "Lea deck"
  end

  test "at turn 1 each seat sees both hands, the piles, empty lanes and the turn's limits" do
    duel = started

    %i[challenger opponent].each do |role|
      seen = view(duel, role)
      mine, theirs = [ role, other(role) ].map { (it == :challenger ? ORDER : OTHER_ORDER).first(4) }

      assert_equal [ mine, theirs ], [ seen.mine.hand.map(&:index), seen.theirs.hand.map(&:index) ]
      assert_equal [ 4, 4, 0, 0, 0, 0 ], [ seen.mine.pile_count, seen.theirs.pile_count, seen.mine.score, seen.theirs.score,
        seen.mine.cards_out, seen.theirs.cards_out ]
      assert_equal [ [ 1, [], [], 0 ], [ 2, [], [], 0 ], [ 3, [], [], 0 ] ], seen.lanes.map { [ it.number, it.mine, it.theirs, it.figure ] }
      assert_equal [ :active, 1, 20, 3, 3, 4, 4, duel.move_deadline_at ],
        [ seen.state, seen.turn, seen.budget, seen.most_cards_a_turn, seen.lane_places, seen.turn_count, seen.hand_size, seen.deadline ]
      assert_equal [ nil, false, [], nil, nil, false ], [ seen.committed, seen.other_ready, seen.turns, seen.ending, seen.outcome, seen.practice ]
    end
    assert_equal [ [ 6, 2, 7 ], [ 1, 6, 5 ] ],
      [ view(duel, :challenger).mine.hand.first, view(duel, :opponent).mine.hand.first ].map { [ it.attack, it.defence, it.cost ] }
    assert_equal [ 2, 6 ], [ view(duel, :challenger), view(duel, :opponent) ].map { it.mine.hand.first.full_defence }
    assert_nothing_hidden(duel)
  end

  test "the own draw pile is listed by title whatever the draw order, and the other side's never" do
    duel = started
    duel.update!(challenger_draw_order: ORDER.reverse)

    seen = view(duel, :challenger, locale: :en)

    assert_equal [ 0, 1, 2, 3 ], seen.mine.pile.map(&:index).sort
    titles = seen.mine.pile.map { it.card.title }
    assert_equal titles.sort_by { I18n.transliterate(it).downcase }, titles
    assert_equal seen.mine.pile_count, seen.mine.pile.size
    assert_equal [ [], 4 ], [ seen.theirs.pile, seen.theirs.pile_count ]
    assert_equal [ 0, 1, 2, 3 ], view(duel, :challenger).mine.pile.map(&:index)
    assert_nothing_hidden(duel)
  end

  test "a turn keeps the other hand as it stood when it opened, at full defence" do
    duel = started
    commit(duel, :challenger, [ 0, 1 ])
    commit(duel, :opponent, [ 0, 1 ])
    reveal(duel)

    seen = view(duel, :challenger)

    assert_equal OTHER_ORDER.first(4), seen.turns.first.their_hand.map(&:index)
    assert_equal [ 6 ], seen.turns.first.their_hand.map(&:defence).uniq
    assert_equal OTHER_ORDER.first(5) - [ 0 ], seen.theirs.hand.map(&:index)
  end

  test "a card shown in a language carries its Steam review figures" do
    duel = started
    season_id = duel.snapshot(:challenger).first[:card_season_id]
    give_review_figures(season_id, count: 1200, positive_percent: 91)

    face = view(duel, :challenger, locale: :en).mine.hand.first

    assert_equal [ 1200, 91 ], [ face.reviews.count, face.reviews.positive_percent.to_i ]
    assert_nil view(duel, :challenger).mine.hand.first.reviews
  end

  test "the other seat's commit changes only its ready mark and the move number" do
    duel = started
    before = view(duel, :opponent, locale: :en)

    commit(duel, :challenger, [ 0, 1 ], [ 1, 2 ])

    assert_equal before.with(other_ready: true, move_number: before.move_number + 1), view(duel, :opponent, locale: :en)
    assert_nothing_hidden(duel)
  end

  test "a seat's own commit is listed with its lanes and leaves its hand as it was" do
    duel = started
    before = view(duel, :challenger)

    commit(duel, :challenger, [ 1, 2 ], [ 0, 1 ])
    seen = view(duel, :challenger)

    assert_equal [ [ 1, 2 ], [ 0, 1 ] ], seen.committed.map { [ it.card.index, it.lane ] }
    assert_equal before.with(committed: seen.committed, move_number: seen.move_number), seen

    commit(duel, :opponent)

    assert_equal [], view(duel, :opponent).committed
  end

  test "after the revealed turns the lanes, the wear, the cards out, the scores and the journal come from the replay" do
    duel = started
    commit(duel, :challenger, [ 0, 1 ], [ 1, 2 ])
    commit(duel, :opponent, [ 0, 1 ])
    reveal(duel)
    commit(duel, :challenger)
    reveal(duel)
    seat(duel, :challenger).update!(seen_turn: 1)

    seen = view(duel, :challenger, locale: :en)
    board = Game::Duel.find(duel.id).revealed_board
    duel.reload

    assert_equal [ 18, 0 ], [ seen.mine.score, seen.theirs.score ]
    assert_equal [ duel.challenger_score, duel.opponent_score ], [ seen.mine.score, seen.theirs.score ]
    assert_equal board.scores.values, [ seen.mine.score, seen.theirs.score ]
    assert_equal [ duel.challenger_cards_out, duel.opponent_cards_out ], [ seen.mine.cards_out, seen.theirs.cards_out ]
    assert_equal [ 0, 1 ], [ seen.mine.cards_out, seen.theirs.cards_out ]
    assert_equal [ [ [ 0, 1 ] ], [ [ 1, 2 ] ], [] ], seen.lanes.map { |lane| lane.mine.map { [ it.index, it.defence ] } }
    assert_equal [ 2, 2 ], seen.lanes.flat_map(&:mine).map(&:full_defence)
    assert_equal [ [], [], [] ], seen.lanes.map(&:theirs)
    assert_equal [ [ 6, 0, 6 ], [ 6, 0, 6 ], [ 0, 0, 0 ] ], seen.lanes.map { [ it.mine_dealt, it.theirs_dealt, it.figure ] }
    assert_equal [ 2, 3 ], seen.mine.hand.map(&:index).first(2)

    assert_equal [ [ 2, true ], [ 1, false ] ], seen.turns.map { [ it.number, it.unseen ] }
    second, first = seen.turns
    assert_equal [ [], nil ], [ second.mine, second.theirs ]
    assert_equal [ [ 0, 1 ], [ 1, 2 ] ], first.mine.map { [ it.card.index, it.lane ] }
    assert_equal [ 2, 2 ], first.mine.map { it.card.defence }
    strike = first.lanes.first
    assert_equal [ 6, 1, 2, 6, 0, 0 ],
      [ strike.mine_attack, strike.theirs_attack, strike.mine_defence, strike.theirs_defence, strike.mine_dealt, strike.theirs_dealt ]
    assert_equal [ [ [ 0, 2, 1 ] ], [ [ 0, 6, 0 ] ] ],
      [ strike.mine_cards, strike.theirs_cards ].map { |cards| cards.map { [ it.card.index, it.before, it.after ] } }
    assert_predicate seen.mine.hand.first.card, :title
    assert_nil seen.mine.hand.first.card.card_id

    assert_equal [ [], [ 4, 5 ] ], seen.turns.map(&:drawn)
    assert_equal [ [ 6, 0 ], [ 6, 0 ], [ 0, 0 ] ], first.standing_before

    other = view(duel, :opponent)
    assert_equal [ [], [ 6 ] ], other.turns.map(&:drawn)
    assert_equal [ [ 0, 18 ], [ 1, 0 ], [ -6, -6, 0 ] ],
      [ [ other.mine.score, other.theirs.score ], [ other.mine.cards_out, other.theirs.cards_out ], other.lanes.map(&:figure) ]
    assert_equal [ [ true, nil, [] ], [ true, [ 0 ], [ 0, 1 ] ] ],
      other.turns.map { [ it.unseen, it.mine&.map { |placed| placed.card.index }, it.theirs&.map { |placed| placed.card.index } ] }
    assert_nothing_hidden(duel)
  end

  test "a live turn says when the absent other seat loses it, and never the viewer's own lapse" do
    duel = started
    now = Time.current
    seat(duel, :opponent).update!(present_until: now - 5.seconds)

    assert_equal now + 55.seconds, view(duel, :challenger).away_until
    assert_nil view(duel, :opponent).away_until

    commit(duel, :opponent, [ 0, 1 ])
    assert_nil view(duel, :challenger).away_until

    Game::DuelPlacement.where(duel_id: duel.id).delete_all
    seat(duel, :opponent).update!(present_until: now + 5.seconds)
    assert_nil view(duel, :challenger).away_until
  end

  test "a deferred duel names no absence" do
    duel = started(deferred: true)
    duel.seats.each { it.update!(present_until: 1.minute.ago) }

    assert_nil view(duel, :challenger).away_until
    assert_equal duel.move_deadline_at, view(duel, :challenger).deadline
  end

  test "a practice duel has no deadline and no absence" do
    deck_of(@lea, name: "Practice deck")
    duel = Game::StartPracticeDuel.new.call(player: @lea).value!

    seen = view(duel, :challenger)

    assert_equal [ true, nil, nil ], [ seen.practice, seen.deadline, seen.away_until ]
  end

  { points: [ "challenger", :win, :loss ], absence: [ "opponent", :loss, :win ], removed: [ "draw", :draw, :draw ] }.each do |ending, (result, mine, theirs)|
    test "a duel finished by #{ending} has an ending and an outcome and no turn left" do
      duel = started
      commit(duel, :challenger, [ 0, 1 ])
      finish(duel, ending: ending.to_s, result:)

      { challenger: mine, opponent: theirs }.each do |role, outcome|
        seen = view(duel, role)

        assert_equal [ :finished, ending, outcome ], [ seen.state, seen.ending, seen.outcome ]
        assert_equal [ nil, nil, nil, nil, false, nil ], [ seen.turn, seen.budget, seen.deadline, seen.committed, seen.other_ready, seen.away_until ]
        assert_equal [ [], [], [] ], seen.lanes.map { it.mine + it.theirs }
      end
      assert_nothing_hidden(duel)
    end
  end

  test "a seat of another duel is refused" do
    duel = started
    elsewhere = Game::Duel.create!(state: "challenged")
    stranger = Game::DuelSeat.create!(duel: elsewhere, role: "challenger", player_id: @lea.id, status: "left")

    assert_raises(ArgumentError) { Game::LanesDuelView.for(duel, stranger) }
  end

  test "the viewer is warned while their last revealed turn was empty and the duel goes on" do
    duel = started
    commit(duel, :challenger, [ 0, 1 ])
    reveal(duel)

    assert_equal [ false, true ], %i[challenger opponent].map { view(duel, it).empty_turn_warning }

    commit(duel, :challenger, [ 1, 2 ])
    commit(duel, :opponent)
    reveal(duel)

    assert_equal [ false, false ], %i[challenger opponent].map { view(duel, it).empty_turn_warning }
  end

  test "a finished duel warns nobody" do
    duel = started
    reveal(duel)
    finish(duel, ending: "absence", result: "draw")

    assert_not view(duel, :challenger).empty_turn_warning
  end
end
