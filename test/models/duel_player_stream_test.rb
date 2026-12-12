require "test_helper"
require_relative "../../app/domains/game/test/support/lanes_duels"

class DuelPlayerStreamTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels

  setup do
    travel_to Time.zone.now.change(usec: 0)
    befriended_with_decks
    @duel = duel_of(:lanes, deferred: true)
  end

  def notices_of(type) = PlayerStream.notices(Rails.configuration.event_store.read.of_type([ type ]).last)

  # Lea places and Hugo lets the deadline pass, two turns running, which loses Hugo the duel.
  def win_by_absence
    2.times do
      turn = @duel.reload.awaited_turn
      cards = [ { card: next_hand_card(@duel.token), lane: 1 } ]
      Game::PlaceCards.new.call(player: @lea, token: @duel.token, turn:, cards:).value!
      travel 3.days
      sweep_duel_deadlines
    end
  end

  test "a deadline missed, settled by the job, ends the duel for both and refreshes the winner's capsule counters" do
    win_by_absence

    notices = notices_of(Game::DuelFinished)
    assert_equal [ @lea.id, @hugo.id ], notices.select { it[:kind] == "finished" }.map { it[:player_id] }
    assert_equal [ { player_id: @lea.id, topic: "bank", capsules: true } ], notices.select { it[:capsules] }
  end

  test "a finish whose capsule was already won today refreshes no capsule counter" do
    win_by_absence
    @duel.update_columns(capsule: Game::DuelCapsule::ALREADY_WON_TODAY)

    assert_empty notices_of(Game::DuelFinished).select { it[:capsules] }
  end

  test "a challenge lapsed by the job pushes the duels topic to both players" do
    challenge = Game::ChallengeFriend.new.call(player: @hugo, friend_token: @lea.token, days: 2).value!
    travel 49.hours
    sweep_duel_deadlines

    assert_equal "lapsed", challenge.reload.state
    assert_equal [ [ @hugo.id, "lapsed" ], [ @lea.id, "lapsed" ] ].sort, notices_of(Game::DuelChallengeLapsed).map { it.values_at(:player_id, :kind) }.sort
  end
end
