require "test_helper"
require "support/live_duels"
require "support/challenge_scenario"
require_relative "../support/squad_wars"
require_relative "../support/friendships"
require_relative "../../../accounts/test/support/presence_records"

# Members of opposing rosters duel without being friends while the war lasts, and the war's reference rides on the challenge.
class Game::Squads::WarChallengeTest < ActiveSupport::TestCase
  include ChallengeScenario
  include SquadWars
  include Friendships
  include PresenceRecords

  setup do
    build_war
    travel_to @monday + 2.days
    @mine = @ours.first
    @rival = @theirs.first
    [ @mine, @rival ].each { deck_of(it, name: "War deck", values: Array.new(8) { [ 5, 3 ] }) }
    Presences.open(@mine, @rival)
  end

  def war_challenge(**options) = Game::ChallengeFriend.new.call(player: @mine, friend_token: @rival.token, **options)
  def assert_failure(code, result) = assert_equal([ :failure, code ], [ result.failure? && :failure, result.failure ])
  def leave_roster(player) = Game::SquadWarMember.where(player_id: player.id).update_all(left_at: Time.current)

  test "a non-friend on the opposing roster challenges and accepts, the duel carrying the war" do
    duel = war_challenge.value!

    assert_equal @war.id, duel.squad_war_id
    assert Game::AcceptChallenge.new.call(player: @rival, token: duel.token, move_number: duel.move_number).success?
    assert_equal "active", duel.reload.state
  end

  test "the same pair is refused after the war's end and once one has left the roster" do
    leave_roster(@rival)
    assert_failure :not_a_friend, war_challenge
    Game::SquadWarMember.update_all(left_at: nil)

    travel_to @war.ends_at + 1.second
    assert_failure :not_a_friend, war_challenge
  end

  test "squadmates are no war pair, and nobody is eligible through a war before it began" do
    assert_nil Game::Squads::WarBetween.for(@mine, @ours.last)
    assert_not Game::DuelEligibility.allowed?(@mine, @rival, at: @war.starts_at - 1.second)
    assert Game::DuelEligibility.allowed?(@mine, @rival, at: @war.starts_at)
  end

  test "accepting asks the question again with its own time" do
    duel = war_challenge.value!
    leave_roster(@rival)

    assert_failure :not_a_friend, Game::AcceptChallenge.new.call(player: @rival, token: duel.token, move_number: duel.move_number)
  end

  test "two friends on opposing squads duel as friends with the reference set" do
    make_friends(@mine, @rival)

    assert_equal @war.id, war_challenge.value!.squad_war_id
  end

  test "friends outside any war carry no reference" do
    assert_nil send_challenge.value!.squad_war_id
  end

  test "a second pending war challenge to the same opponent is refused, a deferred one included" do
    war_challenge(days: 1).value!

    assert_failure :war_challenge_pending, war_challenge(days: 2)
    assert_equal 1, Game::Duel.where(squad_war_id: @war.id).count
  end

  test "the opposing roster is reachable for a live challenge, one with no page open is not" do
    assert_includes Game::ReachableFriends.call(@mine), @rival
    assert_not_includes Game::ReachableFriends.call(@mine), @ours.last

    forget_presence(@rival)
    assert_not_includes Game::ReachableFriends.call(@mine), @rival
  end
end
