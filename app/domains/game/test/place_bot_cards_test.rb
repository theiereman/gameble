require "test_helper"
require_relative "support/lanes_duels"

# The practice bot's placement of a lanes turn: when it is written, what it reads and the job that sends it.
class Game::PlaceBotCardsTest < ActiveSupport::TestCase
  include LanesDuels
  include ActiveJob::TestHelper

  setup do
    befriended_with_decks
    @duel = Game::StartPracticeDuel.new.call(player: @lea).value!
  end

  def duel = Game::Duel.find(@duel.id)

  test "starting practice again ends the open one and deals a new duel" do
    again = Game::StartPracticeDuel.new.call(player: @lea).value!

    assert_not_equal @duel.id, again.id
    assert_equal [ "finished", "absence" ], [ duel.state, duel.ending ]
  end

  test "a practice duel is ended by its player alone, once" do
    assert_equal :duel_not_found, Game::EndPracticeDuel.new.call(player: @hugo, token: @duel.token).failure

    Game::EndPracticeDuel.new.call(player: @lea, token: @duel.token).value!

    assert_equal [ "finished", "absence" ], [ duel.state, duel.ending ]
    assert_equal :duel_not_found, Game::EndPracticeDuel.new.call(player: @lea, token: @duel.token).failure
  end

  def place_bot(turn: 1) = Game::PlaceBotCards.new.call(token: @duel.token, turn:)

  def place_player(turn: 1, card: duel.draw_order(:challenger).first)
    Game::PlaceCards.new.call(player: @lea, token: @duel.token, turn:, cards: [ { card:, lane: 1 } ]).value!
  end

  def rows(role, turn: 1) = duel.placements.select { it.turn == turn && it.role == role }

  def bot_view
    current = duel
    Game::LanesDuelView.for(current, current.seats.find { it.role == "opponent" })
  end

  def bot_placements = Game::LanesPlanner.for(bot_view, random: Random.new(1)).placements

  test "the turn opening queues the bot, whose job places cards of its hand and leaves the turn waiting" do
    assert_enqueued_with(job: Game::DuelBotJob, queue: "duel_bots") do
      Game::StartPracticeDuel.new.call(player: @hugo)
    end

    Game::DuelBotJob.perform_now(@duel.token, 1)

    assert_not_empty rows("opponent")
    assert_empty rows("opponent").filter_map(&:card_index) - duel.draw_order(:opponent).first(4)
    assert_equal [ 0, 1 ], [ duel.revealed_turns, duel.move_number ]
    assert_equal 1, Rails.configuration.event_store.read.of_type([ Game::DuelCardsPlaced ]).count
  end

  test "the player's placement of the turn is not in what the planner reads" do
    before = bot_view
    expected = bot_placements

    place_player
    after = bot_view

    assert_equal before.board, after.board
    assert_empty after.board.turns
    assert_empty after.lanes.flat_map(&:theirs)
    assert_nil after.committed
    assert_equal before.mine.hand.map(&:index), after.mine.hand.map(&:index)
    assert_equal expected, bot_placements
  end

  test "the placement that completes the turn reveals it and opens the next one for the bot" do
    place_player

    assert_enqueued_with(job: Game::DuelBotJob, args: [ @duel.token, 2 ]) { assert_predicate place_bot, :success? }
    assert_equal 1, duel.revealed_turns
  end

  test "the player's placement after the bot's reveals at once" do
    place_bot

    assert_enqueued_with(job: Game::DuelBotJob, args: [ @duel.token, 2 ]) { place_player }
    assert_equal 1, duel.revealed_turns
  end

  test "a repeat writes nothing more and a turn that is not open is refused" do
    place_bot
    written = rows("opponent")

    assert_equal written, place_bot.value!
    assert_equal written, rows("opponent")
    assert_equal Dry::Monads::Failure(:turn_over), place_bot(turn: 2)
  end

  test "a live duel takes no bot placement" do
    live = duel_of(:lanes)

    assert_equal Dry::Monads::Failure(:duel_not_found), Game::PlaceBotCards.new.call(token: live.token, turn: 1)
    assert_empty live.reload.placements
  end

  test "the sweep replays a lost bot job past the deadline" do
    travel 10.seconds

    assert_includes Game::DuelsDue.call(Time.current), @duel.token
    assert_enqueued_with(job: Game::DuelBotJob, args: [ @duel.token, 1 ]) { Game::SweepDuelDeadlinesJob.perform_now }
    Game::DuelBotJob.perform_now(@duel.token, 1)
    assert_not_includes Game::DuelsDue.call(Time.current), @duel.token
  end
end
