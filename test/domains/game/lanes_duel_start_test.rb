require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/holdings"

class Game::LanesDuelStartTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include Holdings

  setup do
    travel_to Time.zone.now.change(usec: 0)
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    befriend(@lea, @hugo)
  end

  def deck_of(player, size, name: "Deck", attack: 3, defence: 2)
    ids = ranked_cards(player, size)
    Catalog::CardSeason.where(id: ids).update_all(duel_attack: attack, duel_defence: defence)
    deck = Game::CreateDeck.new.call(player:, name:).value!
    ids.each.with_index(1) { |id, slot| Game::DeckCard.create!(deck:, slot:, card_season_id: id, card_id: card_of(id)) }
    deck
  end

  def challenge(days: nil, deck_token: nil) = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days:, deck_token:)

  def accept(duel, deck_token: nil)
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number, deck_token:)
  end

  def seat(duel, role) = Game::DuelSeat.find_by!(duel_id: duel.id, role: role.to_s)

  def assert_permutations(duel)
    %i[challenger opponent].each { assert_equal (0...duel.snapshot(it).size).to_a, duel.draw_order(it).sort }
  end

  test "a live duel starts from a snapshot of 12 and of 8 cards, two drawn orders and a deadline of 45 seconds" do
    mine = deck_of(@lea, 12, name: "Mine")
    hugo = deck_of(@hugo, 8)
    duel = challenge.value!

    assert_equal [ "challenged", 3, "live", nil, nil, 60.seconds.from_now ],
      [ duel.state, duel.rules_version, duel.mode, duel.turn_days, duel.shot_days, duel.move_deadline_at ]
    assert_empty duel.challenger_draw_order.to_a
    started = accept(duel).value!

    assert_equal [ "active", 12, 8, 0, 45.seconds.from_now, nil, nil ],
      [ started.state, started.snapshot(:challenger).size, started.snapshot(:opponent).size, started.revealed_turns, started.move_deadline_at,
        started.shooter, started.challenger_life ]
    assert_permutations started
    assert_equal [ mine.token, hugo.token ], [ seat(started, :challenger).deck_token, seat(started, :opponent).deck_token ]
    assert_equal "seated", seat(started, :opponent).status
    assert_equal [ started.token, started.move_number ], enqueued_jobs.select { it["job_class"] == "Game::DuelDeadlineJob" }.last["arguments"]
  end

  test "a deferred duel stores its days as turn days and keeps the 48 hours of the challenge" do
    deck_of(@lea, 8)
    deck_of(@hugo, 10)
    duel = challenge(days: 2).value!

    assert_equal [ 2, nil, 48.hours.from_now ], [ duel.turn_days, duel.shot_days, duel.move_deadline_at ]
    travel 1.hour
    started = accept(duel).value!

    assert_equal [ "active", 48.hours.from_now - 1.hour, 8, 10 ], [ started.state, started.move_deadline_at, started.snapshot(:challenger).size, started.snapshot(:opponent).size ]
    assert_permutations started
    assert_includes enqueued_jobs.map { it["job_class"] }, "Game::DuelReminderJob"
  end

  test "a practice duel starts against the bot's eight cards with a deadline of one second and the bot's job" do
    deck_of(@lea, 12)
    duel = Game::StartPracticeDuel.new.call(player: @lea).value!

    assert_equal [ "active", 3, "practice", 12, 8, 0, 1.second.from_now ],
      [ duel.state, duel.rules_version, duel.mode, duel.snapshot(:challenger).size, duel.snapshot(:opponent).size, duel.revealed_turns, duel.move_deadline_at ]
    assert_permutations duel
    assert_equal [ duel.token, duel.move_number ], enqueued_jobs.select { it["job_class"] == "Game::DuelBotJob" }.last["arguments"]
    assert_nil seat(duel, :opponent).deck_token
  end

  test "a game deck keeps its recipe on the seat until its owner edits it" do
    game = deck_of(@lea, 8, name: "Game")
    game.update_columns(recipe: "stars")
    deck_of(@hugo, 8).update_columns(recipe: "cults", edited_at: Time.current)
    duel = challenge.value!
    started = accept(duel).value!

    assert_equal [ "stars", nil ], [ seat(started, :challenger).recipe, seat(started, :opponent).recipe ]
  end

  test "a deck changed after its commit changes nothing in the duel" do
    mine = deck_of(@lea, 8)
    deck_of(@hugo, 8)
    duel = challenge.value!
    frozen = duel.snapshot(:challenger)

    Catalog::CardSeason.where(id: Game::DeckCard.where(deck_id: mine.id).select(:card_season_id)).update_all(duel_attack: 1, duel_defence: 1)
    Game::DeckCard.where(deck_id: mine.id, slot: 1).destroy_all

    assert_equal frozen, Game::Duel.find(duel.id).snapshot(:challenger)
    assert_equal frozen, accept(duel).value!.snapshot(:challenger)
  end

  test "each start operation refuses a deck over budget and starts with one that fits" do
    dear = deck_of(@lea, 8, name: "Dear", attack: 8, defence: 4)
    deck_of(@hugo, 8, name: "Fits")

    assert_equal :deck_over_budget, challenge(deck_token: dear.token).failure
    assert_equal :deck_over_budget, Game::StartPracticeDuel.new.call(player: @lea).failure
    assert_equal :deck_over_budget, challenge.failure
    Catalog::CardSeason.where(id: Game::DeckCard.where(deck_id: dear.id).select(:card_season_id)).update_all(duel_attack: 5, duel_defence: 3)
    duel = challenge.value!
    deck_of(@hugo, 8, name: "Dear too", attack: 8, defence: 4)
    assert_equal :deck_over_budget, accept(duel, deck_token: Game::Deck.find_by!(name: "Dear too").token).failure
    assert accept(duel).success?
  end

  test "a deferred challenge from a trade refuses a deck over budget and stores its days as turn days" do
    mine = catalog_card_seasons(:portal_one).id
    theirs = catalog_card_seasons(:rare_card_one).id
    hold(@lea, mine, 3)
    hold(@hugo, theirs, 2)
    trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { theirs => 1 }, request: { mine => 2 }).value!
    dear = deck_of(@lea, 8, name: "Dear", attack: 8, defence: 4)

    assert_equal :deck_over_budget, Game::ChallengeFromTrade.new.call(player: @lea, trade_id: trade.id, days: 1, deck_token: dear.token).failure
    Catalog::CardSeason.where(id: Game::DeckCard.where(deck_id: dear.id).select(:card_season_id)).update_all(duel_attack: 5, duel_defence: 3)
    duel = Game::ChallengeFromTrade.new.call(player: @lea, trade_id: trade.id, days: 1).value!

    assert_equal [ 1, nil, "challenged" ], [ duel.turn_days, duel.shot_days, duel.state ]
  end
end
