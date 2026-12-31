require "test_helper"

# The guided first duel: what each turn's explanation says must have happened on the board.
class Game::GuidedDuelTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup { @lea = accounts_players(:player) }

  def start = Game::StartGuidedDuel.new.call(player: @lea).value!

  def steps(duel) = Game::GuidedDuel.steps(duel.reload.revealed_board)

  def play(duel, cards = steps(duel).select { it.act == :play }.map { { card: it.card, slot: it.slot } })
    turn = duel.reload.awaited_turn
    Game::PlaceCards.new.call(player: @lea, token: duel.token, turn:, cards:).value!
    Game::PlaceBotCards.new.call(token: duel.token, turn:).value!
    duel.reload.revealed_board
  end

  test "a player with no deck learns on a scripted practice duel, which replaces the practice left open" do
    left = start
    duel = start

    assert_equal [ "finished", "absence" ], [ left.reload.state, left.ending ]
    assert_equal [ true, "practice", "active" ], [ duel.guided, duel.mode, duel.state ]
  end

  # The board once the script is over and the player has played these cards alone, against a bot that plays the given ones.
  def played_alone(*turns, bot: {})
    duel = start
    3.times { play(duel) }
    turns.each_with_index.reduce(duel.reload.revealed_board) do |board, (cards, turn)|
      placed = { challenger: placements(Game::GuidedDuel::DECK, cards), opponent: placements(Game::GuidedDuel::BOT_DECK, turn.zero? ? bot : {}) }
      placed.each { |role, own| assert_nil rules.refusal(board, role, own) }
      rules.reveal(board, **placed)
    end
  end

  def placements(deck, cards) = cards.map { |appid, slot| rules::Placement.new(card: deck.index(appid), slot:) }

  def rules = Game::DuelRules.arena

  def explained(board) = Game::GuidedDuel.steps(board).map(&:key)

  test "following the script shows what each turn explains and brings the first family into play" do
    duel = start

    first = play(duel)
    assert_equal 3, first.lead(:challenger)

    clash = play(duel)
    assert_nil clash.slots(:challenger)[2]
    assert_equal 1, clash.scores.fetch(:opponent)

    summoned = play(duel)
    assert_equal 2, summoned.turns.last.events.count { it.kind == :summon }
    assert_equal 3, rules::Families.counts(summoned.slots(:challenger), ->(unit) { summoned.unit_card(:challenger, unit) })[:fps]
  end

  test "every scripted turn leaves nothing else to play, so its end is never in doubt" do
    duel = start
    3.times do
      board = duel.reload.revealed_board
      assert_equal board.energy, steps(duel).select { it.act == :play }.sum { board.card(:challenger, it.card).cost }
      play(duel)
    end
  end

  test "once the family is explained the player finishes the duel alone, no move asked of them" do
    assert_equal %i[family your_turn], explained(played_alone)
    assert_equal [ :read ], Game::GuidedDuel.steps(played_alone).map(&:act).uniq
  end

  test "the short pile runs dry on the first turn played alone, whatever the player does" do
    [ {}, { Game::GuidedDuel::READY_OR_NOT => 2, Game::GuidedDuel::ION_FURY => 4 } ].each do |cards|
      board = played_alone(cards)
      assert_equal [ :fatigue ], explained(board)
      assert_equal 1, board.fatigue(:challenger)
    end
  end

  test "what the player meets alone is explained once it has happened, one thing at a time and never twice" do
    turns = [ {}, { Game::GuidedDuel::COUNTER_STRIKE => 2 }, {}, {} ]
    struck_by_the_edge = { 617480 => 1 }

    assert_equal [ [ :fatigue ], [ :legendary ], [ :edge ], [] ], (1..4).map { explained(played_alone(*turns.first(it), bot: struck_by_the_edge)) }
  end

  test "after the script the bot plans its own turns" do
    duel = start
    3.times { play(duel) }

    assert_nil Game::GuidedDuel.bot_placements(duel.reload.revealed_board)
    assert_equal 4, play(duel, []).revealed_turns
  end

  test "a player who leaves the script plays on against the bot's own plans, without explanations" do
    duel = start
    play(duel, [])

    assert_empty steps(duel)
    assert_equal 2, play(duel, []).revealed_turns
  end
end
