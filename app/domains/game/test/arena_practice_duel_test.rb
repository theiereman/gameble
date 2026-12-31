require "test_helper"
require "support/decks"

# A season practice duel against the bot, from the season deck to the last turn.
class Game::ArenaPracticeDuelTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include Decks

  setup do
    @lea = accounts_players(:player)
    arena_deck_of(@lea)
  end

  def start = Game::StartPracticeDuel.new.call(player: @lea).value!

  def place(duel, cards) = Game::PlaceCards.new.call(player: @lea, token: duel.token, turn: duel.awaited_turn, cards:)

  def bot_turn(duel) = Game::PlaceBotCards.new.call(token: duel.token, turn: duel.awaited_turn)

  test "a practice duel freezes the season deck and a bot deck of fifteen cards each under the season rules" do
    duel = start

    assert_equal [ "active", 4, 15, 15 ], [ duel.state, duel.rules_version, duel.snapshot(:challenger).size, duel.snapshot(:opponent).size ]
    assert_equal 4, duel.revealed_board.hand(:challenger).size
  end

  test "a player without a season deck practises with a loadout" do
    duel = Game::StartPracticeDuel.new.call(player: accounts_players(:moderator)).value!

    assert_equal Game::Loadouts.default.token, duel.seats.find_by!(role: "challenger").deck_token
  end

  test "a placement in a closed slot is refused and a legal one is revealed with the bot's" do
    duel = start
    cards = duel.snapshot(:challenger)
    card = cards.each_index.min_by { cards[it][:cost] }
    duel.update_columns(challenger_draw_order: [ card ] + (duel.draw_order(:challenger) - [ card ]))

    assert_equal Dry::Monads::Failure(:slot_closed), place(duel, [ { card:, slot: 0 } ])

    place(duel, [ { card:, slot: 2 } ]).value!
    bot_turn(duel).value!
    duel.reload

    assert_equal 1, duel.revealed_turns
    assert_equal 3, duel.placements.find_by!(role: "challenger").lane
    assert_equal [ Game::DuelRules.arena::Placement.new(card:, slot: 2) ], duel.revealed_board.turns.last.placements.fetch(:challenger)
  end

  test "a practice duel plays to its end" do
    duel = start
    until duel.reload.state == "finished"
      board = duel.revealed_board
      cards = Game::ArenaPlanner.new(board:, role: :challenger, random: Random.new(duel.revealed_turns)).placements.map(&:to_h)
      place(duel, cards).value!
      bot_turn(duel).value!
    end

    assert_includes %w[points spent], duel.ending
    assert_includes %w[challenger opponent draw], duel.result
  end
end
