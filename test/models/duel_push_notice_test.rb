require "test_helper"
require_relative "../../app/domains/game/test/support/lanes_duels"

class DuelPushNoticeTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels

  setup do
    travel_to Time.zone.now.change(usec: 0)
    befriended_with_decks
  end

  def challenge = challenge_of(:lanes, deferred: true)

  def accept(duel) = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.reload.move_number).value!

  def place(player, duel)
    duel = duel.reload
    role = player == @lea ? :challenger : :opponent
    cards = [ { card: next_hand_card(duel.token, role), lane: 1 } ]
    Game::PlaceCards.new.call(player:, token: duel.token, turn: duel.awaited_turn, cards:).value!
  end

  def pushed = enqueued_jobs.select { it[:job] == PushNoticeJob }.flat_map { it[:args].first }.map { it.symbolize_keys.slice(:player_id, :kind) }

  def both(kind) = [ @lea, @hugo ].map { { player_id: it.id, kind: } }

  test "the challenge and the acceptance are pushed to who must hear, after commit" do
    duel = challenge
    assert_equal [ { player_id: @hugo.id, kind: "duel_received" } ], pushed

    clear_enqueued_jobs
    accept(duel)
    assert_equal [ { player_id: @lea.id, kind: "duel_accepted" } ], pushed
  end

  test "a placement pushes nothing and the reveal pushes both players" do
    duel = challenge
    accept(duel)
    clear_enqueued_jobs

    place(@lea, duel)
    assert_empty pushed

    place(@hugo, duel)
    assert_equal both("duel_your_turn").sort_by { it[:player_id] }, pushed.sort_by { it[:player_id] }
  end

  test "a refusal tells the challenger nothing" do
    duel = challenge
    clear_enqueued_jobs
    Game::RefuseChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!

    assert_empty pushed
  end

  test "a lapsed challenge is pushed to its sender" do
    challenge
    clear_enqueued_jobs
    travel 49.hours
    sweep_duel_deadlines

    assert_equal [ { player_id: @lea.id, kind: "duel_lapsed" } ], pushed
  end

  test "a duel ended by a removal is pushed to the other player" do
    duel = challenge
    accept(duel)
    clear_enqueued_jobs
    Game::LoseByRemoval.new.call(player: @hugo).value!

    assert_includes pushed, { player_id: @lea.id, kind: "duel_finished" }
  end

  test "the reminder is queued 2 hours before the deadline and pushes the player who has not placed" do
    duel = challenge
    accept(duel)
    reminder = enqueued_jobs.find { it[:job] == Game::DuelReminderJob }
    assert_in_delta (duel.reload.move_deadline_at - 2.hours).to_f, reminder[:at], 1

    place(@lea, duel)
    clear_enqueued_jobs
    travel_to duel.reload.move_deadline_at - 2.hours
    Game::DuelReminderJob.perform_now(duel.token, duel.awaited_turn)

    assert_equal [ { player_id: @hugo.id, kind: "duel_reminder" } ], pushed
  end

  test "a reminder queued before a first placement moved the deadline does nothing" do
    duel = challenge
    travel 47.hours
    accept(duel)
    first_mark = duel.reload.move_deadline_at - 2.hours
    place(@lea, duel)
    assert_operator duel.reload.move_deadline_at - 2.hours, :>, first_mark
    clear_enqueued_jobs

    Game::DuelReminderJob.perform_now(duel.token, duel.awaited_turn)

    assert_empty pushed
  end

  test "a live duel pushes nothing" do
    duel = duel_of(:lanes)
    clear_enqueued_jobs
    place(@lea, duel)
    place(@hugo, duel)

    assert_empty pushed
  end
end
