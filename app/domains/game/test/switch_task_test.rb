require "test_helper"
require "support/rake_tasks"
require "support/trade_duel_scenario"
require_relative "support/stranded_trades"
require "support/decks"

class Game::SwitchTaskTest < ActiveSupport::TestCase
  include RakeTasks
  include TradeDuelScenario
  include StrandedTrades
  include Decks

  setup do
    @count = rake_task("game:count_switch_leftovers")
    @switch = rake_task("game:switch_to_rules_version_3")
  end

  def run_task(task) = capture_io { task.execute }.first.lines(chomp: true).map { it.split(": ", 2).last }

  def seed
    strand_trade
    live = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 2).value!
    Game::DuelSeum.delete_all
    Game::DuelSeum.create!(player_id: @lea.id, opponent_id: @hugo.id, notches: 2)
    @game_deck = Game::Deck.where(player_id: @lea.id).order(:id).first
    @game_deck.update!(recipe: "stars", edited_at: nil)
    Game::DeckCard.where(deck_id: @game_deck.id, slot: 8).delete_all
    @own_deck = Game::Deck.where(player_id: @hugo.id).order(:id).first
    @own_deck.update!(edited_at: Time.current)
    give_duel_values(Game::DeckCard.where(deck_id: @own_deck.id).pluck(:card_season_id), attack: 10, defence: 5)
    live
  end

  def under_new_rules
    release_shooting_rules
    yield
  ensure
    force_shooting_rules
  end

  def cards_of(deck) = Game::DeckCard.where(deck_id: deck.id).order(:slot).pluck(:card_season_id)

  def events(type) = Rails.configuration.event_store.read.of_type([ type ]).count

  test "the counts are read with writes prevented and change nothing" do
    live = seed
    prevented = []
    record = ->(*) { prevented << ApplicationRecord.current_preventing_writes }

    lines = under_new_rules { ActiveSupport::Notifications.subscribed(record, "sql.active_record") { run_task(@count) } }

    assert_equal [ true ], prevented.uniq
    assert_equal "1 open version-2 duel(s): challenged deferred 1; 0 with a stake", lines[0]
    assert_equal "1 seum gauge(s)", lines[1]
    assert_equal "1 stored deck(s) over the budget of 85: 1 of players' own, 0 game deck(s)", lines[2]
    assert_equal "1 stranded trade(s)", lines[3]
    assert_equal [ "challenged", "duelled", 1 ], [ live.reload.state, @trade.reload.status, Game::DuelSeum.count ]
  end

  test "the switch does what was counted, and a second run finds nothing" do
    live = seed
    own_cards = cards_of(@own_deck)
    announced = under_new_rules { run_task(@count) }

    lines = under_new_rules { run_task(@switch) }

    assert_equal announced, lines.shift(announced.size)
    assert_equal [ 8, own_cards ], [ cards_of(@game_deck).size, cards_of(@own_deck) ]
    assert_equal "1 open version-2 duel(s) ended", lines[0]
    assert_equal "1 seum gauge(s) deleted", lines[1]
    assert_match(/\Agame decks rebuilt for 1 player\(s\)/, lines[2])
    assert_equal [ "1 stranded trade(s) closed", "done" ], lines.last(2)
    assert_equal [ "lapsed", "cancelled", 0 ], [ live.reload.state, @trade.reload.status, Game::DuelSeum.count ]
    assert_equal 1, events(Game::SeumRetired)

    again = under_new_rules { run_task(@switch) }.drop(announced.size)

    assert_equal [ "0 open version-2 duel(s) ended", "0 seum gauge(s) deleted" ], again.first(2)
    assert_match(/\Agame decks rebuilt for 0 player\(s\)/, again[2])
    assert_equal [ "0 stranded trade(s) closed", "nothing left to do" ], again.last(2)
    assert_equal 1, events(Game::SeumRetired)
  end

  test "an open duel with a stake is counted as one" do
    challenge_from_trade.value!

    lines = under_new_rules { run_task(@count) }

    assert_equal "1 open version-2 duel(s): challenged deferred 1; 1 with a stake", lines.first
  end
end
