require "test_helper"

# The guided first duel, played to its script: what each turn's explanation says must have happened on the board.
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

  def attack(board, slot) = Game::DuelRules.arena.standing(board, :challenger).fetch(slot).fetch(:attack)

  test "a player with no deck learns on a scripted practice duel, which replaces the practice left open" do
    left = start
    duel = start

    assert_equal [ "finished", "absence" ], [ left.reload.state, left.ending ]
    assert_equal [ true, "practice", "active" ], [ duel.guided, duel.mode, duel.state ]
  end

  test "following the script to the end shows what each turn explains and wins on points in six turns" do
    duel = start

    first = play(duel)
    assert_equal 3, first.lead(:challenger)

    clash = play(duel)
    assert_nil clash.slots(:challenger)[2]
    assert_equal 1, clash.scores.fetch(:opponent)

    summoned = play(duel)
    assert_equal 2, summoned.turns.last.events.count { it.kind == :summon }
    assert_equal 3, Game::DuelRules.arena::Families.counts(summoned.slots(:challenger), ->(unit) { summoned.unit_card(:challenger, unit) })[:fps]
    assert_equal [ [ :challenger, 3, 4 ], [ :opponent, 4, 3 ] ], summoned.turns.last.events.select { it.kind == :hit && it.slot != 2 }.map { [ it.role, it.slot, it.by ] }

    play(duel)
    legendary = play(duel)
    assert_equal [ 1, 4 ], legendary.turns.last.events.select { it.role == :opponent && it.kind == :hit && it.by.nil? }.map(&:slot)
    assert_operator attack(legendary, 2), :>, 6

    play(duel)
    assert_equal [ "finished", "points", "challenger", 6 ], [ duel.state, duel.ending, duel.result, duel.revealed_turns ]
  end

  test "every turn but the last leaves nothing else to play, so its end is never in doubt" do
    duel = start
    5.times do
      board = duel.reload.revealed_board
      assert_equal board.energy, steps(duel).select { it.act == :play }.sum { board.card(:challenger, it.card).cost }
      play(duel)
    end
    assert_empty Game::DuelRules.arena.free_slots(duel.reload.revealed_board, :challenger)
  end

  test "a player who leaves the script plays on against the bot's own plans, without explanations" do
    duel = start
    play(duel, [])

    assert_empty steps(duel)
    assert_equal 2, play(duel, []).revealed_turns
  end
end
