require "test_helper"
require "support/live_duels"
require "support/shooting_duels"
require_relative "../../accounts/test/support/player_records"
require_relative "../../accounts/test/support/player_changes"

# Game::LapseChallenge and Game::EndChallengesOf: a challenge ends with no result, on its deadline or when a player's
# situation changes, and an accepted duel is left alone.
class Game::LapseChallengeTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include ShootingDuels
  include PlayerRecords
  include PlayerChanges

  setup do
    travel_to Time.zone.now.change(usec: 0)
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @other = accounts_players(:administrator)
    shooting_deck(@lea, values: Array.new(8) { |index| [ index + 3, 2 ] })
    shooting_deck(@hugo)
    befriend(@lea, @hugo)
  end

  def challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!

  def lapse(duel, player: @hugo, move_number: duel.move_number)
    Game::LapseChallenge.new.call(player:, token: duel.token, move_number:)
  end

  def end_challenges(player, partner: nil) = Game::EndChallengesOf.new.call(player:, partner:)

  def lapsed_events = Rails.configuration.event_store.read.of_type([ Game::DuelChallengeLapsed ]).to_a

  def ended_with_no_result?(duel)
    duel.reload
    [ "lapsed", nil, %w[left left] ] == [ duel.state, duel.result, duel.seats.map(&:status) ]
  end

  test "a challenge past its deadline lapses with no result, takes the move forward and publishes once" do
    duel = challenge
    travel 63.seconds

    lapse(duel).value!

    assert ended_with_no_result?(duel)
    assert_equal [ 1, nil ], [ duel.move_number, duel.started_at ]
    assert_equal [ [ duel.id, @lea.id, @hugo.id ] ], lapsed_events.map { [ it.data[:duel_id], it.data[:challenger_id], it.data[:opponent_id] ] }
  end

  test "before the deadline the challenge stays open" do
    duel = challenge

    assert_equal :not_due, lapse(duel).failure
    assert_equal "challenged", duel.reload.state
    assert_empty lapsed_events
  end

  test "a stale move number, a stranger and a malformed token are refused" do
    duel = challenge
    travel 63.seconds

    assert_equal :not_due, lapse(duel, move_number: duel.move_number + 1).failure
    assert_equal :duel_not_found, lapse(duel, player: @other).failure
    assert_equal :duel_not_found, Game::LapseChallenge.new.call(player: @hugo, token: nil, move_number: 0).failure
    assert_equal "challenged", duel.reload.state
  end

  test "a lapsed challenge cannot lapse again" do
    duel = challenge
    travel 63.seconds
    lapse(duel).value!

    assert_equal :not_due, lapse(duel, move_number: duel.reload.move_number).failure
    assert_equal 1, lapsed_events.size
  end

  test "ending the challenges of the invited player lapses the open challenge at once" do
    duel = challenge

    assert_equal @hugo, end_challenges(@hugo).value!

    assert ended_with_no_result?(duel)
    assert_equal 1, lapsed_events.size
  end

  test "ending the challenges of a player with none does nothing" do
    challenge

    assert end_challenges(@other).success?
    assert_empty lapsed_events
  end

  test "with a partner only the challenge shared with that partner ends" do
    duel = challenge

    end_challenges(@lea, partner: @other).value!
    assert_equal "challenged", duel.reload.state

    end_challenges(@lea, partner: @hugo).value!
    assert ended_with_no_result?(duel)
  end

  test "an accepted duel is not a challenge and stays active" do
    duel = challenge
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!

    end_challenges(@hugo).value!

    assert_equal "active", duel.reload.state
    assert_empty lapsed_events
  end

  test "something other than a saved player is refused" do
    assert_equal :player_required, end_challenges(nil).failure
    assert_equal :player_required, end_challenges(unsaved_player).failure
  end
end
