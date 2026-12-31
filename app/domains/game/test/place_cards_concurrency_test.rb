require "test_helper"
require "support/lock_races"
require_relative "support/lanes_in_force"

class Game::PlaceCardsConcurrencyTest < ActiveSupport::TestCase
  include LockRaces
  include LanesInForce

  self.use_transactional_tests = false

  setup do
    @players = [ accounts_players(:player), accounts_players(:moderator) ]
    cards = Array.new(8) { { card_season_id: it + 1, attack: 3, defence: 2 } }
    @duel = Game::Duel.create!(state: "active", rules_version: Game::DuelRules.current, mode: "live", started_at: Time.current,
      move_deadline_at: 45.seconds.from_now, challenger_cards: cards, opponent_cards: cards,
      challenger_draw_order: (0...8).to_a, opponent_draw_order: (0...8).to_a)
    %w[challenger opponent].zip(@players).each do |role, player|
      Game::DuelSeat.create!(duel: @duel, role:, player_id: player.id, status: "seated", mode: "live")
    end
  end

  teardown do
    Game::DuelPlacement.where(duel_id: @duel.id).delete_all
    Game::DuelSeat.where(duel_id: @duel.id).delete_all
    Game::Duel.where(id: @duel.id).delete_all
    purge_events(@players.map(&:id))
  end

  def placing(player)
    -> { Game::PlaceCards.new.call(player: Accounts::PlayerById.call(player.id), token: @duel.token, turn: 1, cards: [ { card: 0, lane: 1 } ]) }
  end

  def assert_one_reveal(results)
    assert results.all?(&:success?), results.inspect
    duel = Game::Duel.uncached { Game::Duel.find(@duel.id) }
    assert_equal [ 1, 2 ], [ duel.revealed_turns, duel.move_number ]
    events = Rails.configuration.event_store.read.stream(Game::Operation.stream_name(@players.first.id)).to_a +
      Rails.configuration.event_store.read.stream(Game::Operation.stream_name(@players.last.id)).to_a
    assert_equal 1, events.grep(Game::DuelTurnRevealed).size
    assert_equal 1, events.grep(Game::DuelCardsPlaced).size
  end

  test "two seats committing at once give one reveal" do
    assert_one_reveal together(*@players.map { placing(it) })
  end

  test "a commit that waits on the other seat's reveals the turn" do
    assert_one_reveal first_holding_the_lock(*@players.map { placing(it) })
  end
end
