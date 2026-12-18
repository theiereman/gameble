require "test_helper"
require "support/live_duels"
require "support/challenge_scenario"
require "support/holdings"
require_relative "../support/squad_wars"
require_relative "../support/friendships"
require_relative "../../../accounts/test/support/presence_records"

# A war challenge ends with the war or the roster seat, counts for nobody, and a stake rides only between connected players.
class Game::Squads::WarChallengeLapseTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ChallengeScenario
  include SquadWars
  include Friendships
  include Holdings
  include PresenceRecords

  setup do
    build_war
    travel_to @monday + 2.days
    @mine = @ours.first
    @rival = @theirs.last
    [ @mine, @rival ].each { deck_of(it, name: "War deck", values: Array.new(8) { [ 5, 3 ] }) }
    Presences.open(@mine, @rival)
    @card = catalog_card_seasons(:portal_one).id
  end

  def war_challenge(**options)
    Game::ChallengeFriend.new.call(player: @mine, friend_token: @rival.token, **options).value!
  end

  def stake!(duel)
    holding = hold(@mine, @card, 2)
    holding.update!(reserved: 1)
    Game::DuelStake.create!(duel:, side: "challenger", card_season_id: @card, quantity: 1, reserved_at: Time.current)
    holding
  end

  test "an unanswered war challenge lapses at the war's end, starts no duel and counts nothing" do
    travel_to @war.ends_at - 1.day
    duel = war_challenge(days: 3)

    travel_to @war.ends_at - 1.minute
    Game::SweepDuelDeadlinesJob.perform_now
    assert_equal "challenged", duel.reload.state

    travel_to @war.ends_at + 1.minute
    Game::SweepDuelDeadlinesJob.perform_now

    assert_equal [ "lapsed", nil ], [ duel.reload.state, duel.result ]
    assert_equal [ 0, 0 ], war_figures.map { it.duels }
  end

  test "a war challenge cannot be accepted once the war is over" do
    duel = war_challenge(days: 3)
    travel_to @war.ends_at + 1.second

    result = Game::AcceptChallenge.new.call(player: @rival, token: duel.token, move_number: duel.move_number)

    assert_equal :challenge_over, result.failure
  end

  test "leaving the squad lapses the pending war challenge and frees its stake" do
    duel = war_challenge(days: 3)
    holding = stake!(duel)

    Game::Squads::LeaveSquad.new.call(player: @rival).value!

    assert_equal "lapsed", duel.reload.state
    assert_equal 0, holding.reload.reserved
    assert_nil Game::DuelStake.find_by(duel_id: duel.id).reserved_at
  end

  test "a staked war duel between players who are not connected is refused at the answer" do
    duel = war_challenge(days: 3)
    stake!(duel)

    result = Game::AcceptChallenge.new.call(player: @rival, token: duel.token, move_number: duel.move_number)

    assert_equal :stake_unavailable, result.failure
  end

  test "a staked war duel between friends is answered, and ends through ReleaseStakes when they stop being connected" do
    make_friends(@mine, @rival)
    duel = war_challenge(days: 3)
    holding = stake!(duel)

    unfriend!(@mine, @rival)
    Game::Squads::LeaveSquad.new.call(player: @rival).value!

    assert_equal "lapsed", duel.reload.state
    assert_equal 0, holding.reload.reserved
  end
end
