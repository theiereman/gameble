require "test_helper"
require_relative "support/lanes_duels"

# A deferred lanes duel: 48 hours for the answer and the first turn together, then its days a turn.
class Game::LanesDeferredDuelTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels

  setup do
    travel_to Time.zone.now.change(usec: 0)
    befriended_with_decks
    go_offline(@hugo)
  end

  def challenge(days: 2) = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days:).value!

  def accept(duel) = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!

  def place(player, duel)
    duel = duel.reload
    role = player == @lea ? :challenger : :opponent
    cards = [ { card: next_hand_card(duel.token, role), lane: duel.awaited_turn.clamp(1, 3) } ]
    Game::PlaceCards.new.call(player:, token: duel.token, turn: duel.awaited_turn, cards:).value!
  end

  def sweep = Game::SweepDuelDeadlinesJob.perform_now

  def events(type) = Rails.configuration.event_store.read.of_type(type).to_a

  def outcome(duel) = duel.reload.then { [ it.state, it.ending, it.result ] }

  def frozen(duel) = duel.attributes.values_at("started_at", "challenger_cards", "opponent_cards", "challenger_draw_order", "opponent_draw_order")

  def deadline_jobs = enqueued_jobs.select { it["job_class"] == Game::DuelDeadlineJob.name }

  test "a turn a day reaches a result on points, each turn revealed once both have placed" do
    duel = accept(challenge)

    4.times do |turn|
      travel 1.day
      place(@lea, duel)
      assert_equal turn, duel.reload.revealed_turns
      place(@hugo, duel)
      assert_equal turn + 1, duel.reload.revealed_turns
      assert_equal 2.days.from_now, duel.move_deadline_at if turn < 3
      sweep
    end

    assert_equal [ "finished", "points" ], outcome(duel).first(2)
  end

  def to_play(player) = Game::DeferredDuels.for(player).map { Game::DeferredDuels.waiting?(it, player) }

  def badges = [ @lea, @hugo ].map { Game::DuelInProgress.badge(it) }

  test "a challenge counts for the friend alone, listed on both sides" do
    challenge

    assert_equal [ [ false ], [ true ] ], [ to_play(@lea), to_play(@hugo) ]
    assert_equal [ 0, 1 ], badges
  end

  test "a duel counts for each seat until it has placed, for neither once both have until the next turn" do
    duel = accept(challenge)
    assert_equal [ [ true ], [ true ], [ 1, 1 ] ], [ to_play(@lea), to_play(@hugo), badges ]

    place(@lea, duel)
    assert_equal [ [ false ], [ true ], [ 0, 1 ] ], [ to_play(@lea), to_play(@hugo), badges ]

    place(@hugo, duel)
    assert_equal [ [ true ], [ true ], [ 1, 1 ] ], [ to_play(@lea), to_play(@hugo), badges ]
  end

  test "a live challenge received counts in the tab" do
    go_online(@hugo)

    Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!

    assert_equal [ 0, 1 ], badges
  end

  test "a challenge nobody answered lapses at 48 hours" do
    duel = challenge(days: 1)
    travel 47.hours
    sweep
    assert_equal "challenged", duel.reload.state

    travel 1.hour
    sweep

    assert_equal [ "lapsed", nil, nil ], outcome(duel)
  end

  test "a duel nobody placed in lapses at 48 hours and keeps what it started with" do
    duel = accept(challenge(days: 1))
    kept = frozen(duel.reload)
    travel 47.hours
    sweep
    assert_equal "active", duel.reload.state

    travel 1.hour + Game::DuelClock::JOB_DELAY
    Game::DuelDeadlineJob.perform_now(duel.token, 1)

    assert_equal [ "lapsed", nil, nil ], outcome(duel)
    assert_equal kept, frozen(duel)
    assert_equal [ nil, %w[left left] ], [ duel.capsule, duel.seats.map(&:status) ]
    assert_equal 1, events(Game::DuelChallengeLapsed).size
  end

  test "a missed deadline is an empty turn and the second one loses, even when it does not follow the first" do
    duel = accept(challenge(days: 1))
    place(@lea, duel)
    travel 48.hours + Game::DuelClock::JOB_DELAY
    sweep
    assert_equal [ "active", [ 1 ] ], [ duel.reload.state, duel.revealed_board.empty_turns[:opponent] ]

    place(@lea, duel)
    place(@hugo, duel)
    place(@lea, duel)
    travel 1.day + Game::DuelClock::JOB_DELAY
    sweep

    assert_equal [ "finished", "absence", "challenger" ], outcome(duel)
  end

  test "a first placement after a late acceptance keeps the other seat its days from the acceptance" do
    duel = challenge
    travel 47.hours
    active = accept(duel)
    assert_equal 1.hour.from_now, active.move_deadline_at
    clear_enqueued_jobs

    place(@lea, active)

    assert_equal 2.days.from_now, active.reload.move_deadline_at
    assert_equal [ [ active.token, 1 ] ], deadline_jobs.map { it["arguments"] }
    travel 1.day
    sweep
    assert_equal 0, active.reload.revealed_turns

    place(@hugo, active)

    assert_equal [ "active", 1 ], [ active.reload.state, active.revealed_turns ]
  end

  test "a late acceptor who never places has an empty turn once their days have passed" do
    duel = challenge
    travel 47.hours
    active = accept(duel)
    place(@hugo, active)
    travel 2.days + Game::DuelClock::JOB_DELAY

    sweep

    assert_equal [ 1, [ 1 ] ], [ active.reload.revealed_turns, active.revealed_board.empty_turns[:challenger] ]
  end

  test "a first placement leaves the 48 hours when they end later than the days a turn" do
    duel = accept(challenge(days: 1))

    assert_no_changes -> { duel.reload.move_deadline_at } do
      place(@lea, duel)
    end
  end
end
