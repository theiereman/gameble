require "test_helper"
require "support/holdings"
require_relative "support/lanes_duels"

# A live turn is revealed 2 seconds after its deadline; a player who left is waited for 60 seconds, then loses.
class Game::LanesDuelClockTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels
  include Holdings

  setup do
    travel_to Time.zone.now.change(usec: 0)
    befriended_with_decks
  end

  def live_duel
    duel = rigged_lanes_duel(challenger: [ 3, 2 ], opponent: [ 3, 2 ])
    present(duel, :challenger)
    present(duel, :opponent)
    duel
  end

  def seat(duel, role) = Game::DuelSeat.find_by!(duel_id: duel.id, role: role.to_s)

  def present(duel, role, until_at = 1.hour.from_now) = seat(duel, role).update!(present_until: until_at)

  def beat(duel, role) = Game::NoteDuelPresence.new.call(stream_key: seat(duel, role).stream_key)

  def place(player, duel, *cards, turn: duel.reload.revealed_turns + 1)
    Game::PlaceCards.new.call(player:, token: duel.token, turn:, cards: cards.map { |card, lane| { card:, lane: } })
  end

  def settle(duel, stamp = duel.reload.awaited_turn) = Game::DuelDeadlineJob.perform_now(duel.token, stamp)

  def reveal_overdue(duel, turn: duel.reload.awaited_turn) = Game::RevealOverdueTurn.new.call(token: duel.token, turn:)

  def forfeit(duel, turn: duel.reload.awaited_turn) = Game::ForfeitByAbsence.new.call(token: duel.token, turn:)

  def events(type) = Rails.configuration.event_store.read.of_type(type).to_a

  def jobs_of(job) = enqueued_jobs.select { it["job_class"] == job.name }

  def outcome(duel) = duel.reload.then { [ it.state, it.ending, it.result ] }

  test "the first turn ends 45 seconds after acceptance and the next one adds the staging" do
    duel = live_duel
    assert_equal Game::DuelClock::TURN.from_now, duel.move_deadline_at

    travel 47.seconds
    settle(duel)

    assert_equal (Game::DuelClock::TURN + Game::DuelClock::TURN_STAGING).from_now, duel.reload.move_deadline_at
  end

  test "an overdue turn is revealed 2 seconds after its deadline with what is committed" do
    duel = live_duel
    place(@lea, duel, [ 0, 1 ]).value!
    travel 46.seconds
    assert_equal :not_due, reveal_overdue(duel).failure
    settle(duel)
    assert_equal 0, duel.reload.revealed_turns

    travel 1.second
    settle(duel)

    board = duel.reload.revealed_board
    assert_equal [ 1, [ 1 ] ], [ duel.revealed_turns, board.empty_turns[:opponent] ]
    assert_empty board.empty_turns[:challenger]
    assert_equal 1, events(Game::DuelTurnRevealed).size
  end

  test "a second empty turn in a row loses by absence" do
    duel = live_duel
    place(@lea, duel, [ 0, 1 ]).value!
    travel 47.seconds
    settle(duel)
    place(@lea, duel, [ 1, 1 ]).value!
    travel 58.seconds
    settle(duel)

    assert_equal [ "finished", "absence", "challenger" ], outcome(duel)
    assert_equal 1, events(Game::DuelFinished).size
  end

  test "two empty turns by both players are a draw" do
    duel = live_duel
    travel 47.seconds
    settle(duel)
    travel 58.seconds
    settle(duel)

    assert_equal [ "finished", "absence", "draw" ], outcome(duel)
  end

  test "a placement after the deadline and before the job is in, and the turn is revealed once" do
    duel = live_duel
    place(@lea, duel, [ 0, 1 ]).value!
    travel 50.seconds

    place(@hugo, duel, [ 0, 2 ]).value!
    settle(duel, 1)
    assert_equal :turn_over, reveal_overdue(duel, turn: 1).failure

    assert_equal [ 1, 1 ], [ duel.reload.revealed_turns, events(Game::DuelTurnRevealed).size ]
    assert_empty duel.revealed_board.empty_turns[:opponent]
  end

  test "an absent unplaced seat is waited 60 seconds, then loses with the scores standing and no empty turn" do
    duel = live_duel
    present(duel, :challenger, 1.second.from_now)
    travel 62.seconds
    assert_equal :not_due, forfeit(duel).failure
    assert_equal :not_due, reveal_overdue(duel).failure
    settle(duel)
    assert_equal "active", duel.reload.state

    travel 1.second
    settle(duel)

    assert_equal [ "finished", "absence", "opponent" ], outcome(duel)
    assert_equal [ 0, 0, 0, nil ], [ duel.revealed_turns, duel.challenger_score, duel.opponent_score, duel.move_deadline_at ]
    assert_equal 0, Game::DuelPlacement.where(duel_id: duel.id).count
    assert_equal %w[left left], duel.seats.map(&:status)
    assert_equal 1, events(Game::DuelFinished).size
    assert_equal "granted", duel.capsule
  end

  test "a job fired for the turn's deadline comes back when the absent seat's wait ends" do
    duel = live_duel
    present(duel, :challenger, 1.second.from_now)
    travel 47.seconds
    clear_enqueued_jobs

    settle(duel)

    assert_enqueued_with(job: Game::DuelDeadlineJob, args: [ duel.token, 1 ], at: 16.seconds.from_now)
  end

  test "both players absent is a draw" do
    duel = live_duel
    present(duel, :challenger, 1.second.from_now)
    present(duel, :opponent, 1.second.from_now)
    travel 63.seconds

    settle(duel)

    assert_equal [ "finished", "absence", "draw" ], outcome(duel)
  end

  test "a seat that placed then left is not waited for" do
    duel = live_duel
    place(@lea, duel, [ 0, 1 ]).value!
    present(duel, :challenger, 1.second.from_now)
    travel 47.seconds

    settle(duel)

    assert_equal [ "active", 1 ], [ duel.reload.state, duel.revealed_turns ]
  end

  test "a player back after a lapsed lease gets a full turn clock once a turn" do
    duel = live_duel
    present(duel, :challenger, 1.second.from_now)
    move_number = duel.reload.move_number
    travel 30.seconds
    clear_enqueued_jobs

    beat(duel, :challenger)

    assert_equal [ 45.seconds.from_now, move_number + 1 ], [ duel.reload.move_deadline_at, duel.move_number ]
    assert_equal 1, seat(duel, :challenger).clock_restarted_turn
    assert_enqueued_with(job: Game::DuelDeadlineJob, args: [ duel.token, 1 ], at: duel.move_deadline_at + Game::DuelClock::JOB_DELAY)
    assert_equal 1, events(Game::DuelPresenceChanged).size

    travel 10.seconds
    assert_no_changes -> { duel.reload.move_deadline_at } do
      beat(duel, :challenger)
    end
    assert_equal 2, events(Game::DuelPresenceChanged).size
  end

  test "a first connection is published, ending the away time, and restarts no clock" do
    duel = rigged_lanes_duel(challenger: [ 3, 2 ], opponent: [ 3, 2 ])
    move_number = duel.move_number
    travel 20.seconds

    assert_no_changes -> { duel.reload.move_deadline_at } do
      beat(duel, :challenger)
    end
    assert_equal [ move_number + 1, 1 ], [ duel.reload.move_number, events(Game::DuelPresenceChanged).size ]
    assert_nil seat(duel, :challenger).clock_restarted_turn
  end

  test "a departure is published with a new move number, and a lease renewal is not" do
    duel = live_duel
    present(duel, :challenger, 5.seconds.from_now)
    present(duel, :opponent, 5.seconds.from_now)
    move_number = duel.reload.move_number
    travel 2.seconds
    beat(duel, :opponent)
    assert_equal [ move_number, 0 ], [ duel.reload.move_number, events(Game::DuelPresenceChanged).size ]

    travel 4.seconds
    2.times { beat(duel, :opponent) }

    assert_equal [ move_number + 1, 1 ], [ duel.reload.move_number, events(Game::DuelPresenceChanged).size ]
    assert_equal 45.seconds.from_now - 6.seconds, duel.move_deadline_at
  end

  test "an unanswered live or deferred challenge lapses by job and by sweep" do
    live = challenge_of(:lanes)
    travel 61.seconds
    settle(live, 0)
    assert_equal "lapsed", live.reload.state

    deferred = challenge_of(:lanes, deferred: true)
    travel 49.hours
    assert_includes Game::DuelsDue.call(Time.current), deferred.token
    Game::SweepDuelDeadlinesJob.perform_now

    assert_equal "lapsed", deferred.reload.state
  end

  test "an overdue practice turn only replays the bot's job and never closes the human" do
    duel = Game::StartPracticeDuel.new.call(player: @lea).value!
    travel 10.seconds
    clear_enqueued_jobs

    assert_includes Game::DuelsDue.call(Time.current), duel.token
    assert_equal :not_due, reveal_overdue(duel).failure
    assert_equal :not_due, forfeit(duel).failure
    Game::SweepDuelDeadlinesJob.perform_now

    assert_equal [ [ duel.token, 1 ] ], jobs_of(Game::DuelBotJob).map { it["arguments"] }
    assert_equal [ "active", 0 ], [ duel.reload.state, duel.revealed_turns ]

    Game::DuelPlacement.create!(duel:, turn: 1, role: "opponent", position: 1)
    clear_enqueued_jobs
    assert_not_includes Game::DuelsDue.call(Time.current), duel.token
    settle(duel)

    assert_empty enqueued_jobs
  end

  test "an overdue deferred turn is revealed, except a first turn nobody played" do
    go_offline(@hugo)
    duel = duel_of(:lanes, deferred: true)
    travel 3.days
    assert_no_changes -> { duel.reload.attributes } do
      Game::SweepDuelDeadlinesJob.perform_now
    end
    assert_equal :not_due, reveal_overdue(duel).failure

    place(@lea, duel, [ duel.draw_order(:challenger).first, 1 ]).value!
    settle(duel)

    assert_equal [ "active", 1, 2.days.from_now ], [ duel.reload.state, duel.revealed_turns, duel.move_deadline_at ]
  end

  test "the sweep catches a lost job" do
    duel = live_duel
    travel 47.seconds
    assert_includes Game::DuelsDue.call(Time.current), duel.token

    Game::SweepDuelDeadlinesJob.perform_now

    assert_equal 1, duel.reload.revealed_turns
  end

  test "the clock's operations refuse other versions, unknown duels, other turns and ended duels" do
    %i[shooting rounds].each do |kind|
      duel = duel_of(kind)
      assert_equal %i[superseded superseded], [ reveal_overdue(duel, turn: 1).failure, forfeit(duel, turn: 1).failure ], kind
      end_duel(duel)
    end
    duel = live_duel
    under_shooting_rules do
      assert_equal %i[superseded superseded], [ reveal_overdue(duel).failure, forfeit(duel).failure ]
    end

    assert_equal :duel_not_found, Game::RevealOverdueTurn.new.call(token: "x" * 24, turn: 1).failure
    assert_equal :duel_not_found, Game::ForfeitByAbsence.new.call(token: "x" * 24, turn: 1).failure
    assert_equal %i[turn_over turn_over], [ reveal_overdue(duel, turn: 2).failure, forfeit(duel, turn: 2).failure ]
    end_duel(duel)
    assert_equal %i[duel_over duel_over], [ reveal_overdue(duel, turn: 1).failure, forfeit(duel, turn: 1).failure ]
  end

  test "a staked duel ended by the clock settles its pot and records the tier it reaches" do
    mine = catalog_card_seasons(:portal_one).id
    theirs = ranked_cards(@hugo, 1, quantity: 2).sole
    season = Catalog::PublishedSeason.call
    add_a_card_of_each_other_tier(season)
    set_id = insert_set([ theirs ], { complete: 1 }, season:)
    hold(@lea, mine, 3)
    go_offline(@lea)
    trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { theirs => 1 }, request: { mine => 2 }).value!
    challenge = Game::ChallengeFromTrade.new.call(player: @lea, trade_id: trade.id, days: 1).value!
    duel = Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.move_number).value!
    place(@lea, duel, [ duel.draw_order(:challenger).first, 1 ]).value!
    travel 3.days
    settle(duel)
    place(@lea, duel, [ duel.reload.draw_order(:challenger).second, 2 ]).value!
    travel 3.days

    settle(duel)

    assert_equal [ "finished", "absence", "challenger" ], outcome(duel)
    assert_empty Game::DuelStake.reserved
    assert_equal [ { player_id: @lea.id, set_id: } ], events(Game::SetCompleted).map(&:data)
  end
end
