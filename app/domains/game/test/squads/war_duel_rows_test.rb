require "test_helper"
require "support/live_duels"
require "support/challenge_scenario"
require_relative "../support/squad_wars"
require_relative "../../../accounts/test/support/presence_records"

# What an opposing row of the war screen is built from: the week's head-to-head, a challenge still standing, and the clock against the war's end.
class Game::Squads::WarDuelRowsTest < ActiveSupport::TestCase
  include ChallengeScenario
  include SquadWars
  include PresenceRecords

  setup do
    build_war
    travel_to @monday + 2.days
    @mine = @ours.first
    @rival = @theirs.first
    [ @mine, @rival ].each { deck_of(it, name: "War deck", values: Array.new(8) { [ 5, 3 ] }) }
    Presences.open(@mine, @rival)
  end

  def head_to_head = Game::Squads::WarHeadToHead.against(@mine, @war, @theirs).fetch(@rival.id)
  def states = Game::Squads::WarChallengeStates.for(@mine, @war, @theirs)

  test "the head-to-head counts the war's finished duels between the two, a draw apart, and nothing of other wars or practice" do
    assert_equal Game::DuelRecord::NONE, head_to_head

    finish_war_duel(@mine, @rival, at: @monday + 1.day)
    finish_war_duel(@rival, @mine, at: @monday + 1.day)
    finish_war_duel(@mine, @rival, at: @monday + 1.day, result: "draw")
    finish_war_duel(@mine, @rival, at: @monday + 1.day, war: nil)
    finish_war_duel(@mine, @rival, at: @monday + 1.day, ending: "removed")
    finish_war_duel(@mine, @theirs.last, at: @monday + 1.day)

    assert_equal [ 1, 1, 1 ], [ head_to_head.wins, head_to_head.losses, head_to_head.draws ]
  end

  test "a sent challenge stands for its own lapse, 60 seconds live and 48 hours deferred, whatever the answer" do
    assert_empty states

    Game::ChallengeFriend.new.call(player: @mine, friend_token: @rival.token).value!
    assert_equal({ @rival.id => :sent }, states)
    travel 61.seconds
    assert_not_equal :sent, states[@rival.id]
    Game::DuelSeat.where(player_id: [ @mine.id, @rival.id ]).update_all(status: "left")
    Game::Duel.update_all(state: "lapsed", ended_at: Time.current)

    Game::ChallengeFriend.new.call(player: @mine, friend_token: @rival.token, days: 2).value!
    travel 47.hours
    assert_equal({ @rival.id => :sent }, states)
    travel 2.hours
    assert_empty states
  end

  test "an opponent in a live duel is busy" do
    Presences.open(@ours.last)
    deck_of(@ours.last, values: Array.new(8) { [ 5, 3 ] })
    Game::ChallengeFriend.new.call(player: @rival, friend_token: @ours.last.token).value!

    assert_equal({ @rival.id => :busy }, states)
  end

  test "a duel is too late when its latest move deadline falls after the war's end" do
    late = ->(**options) { Game::Squads::WarDuelTiming.too_late?(@war, challenged_at: Time.current, now: Time.current, **options) }

    assert_not late.call(live: true, days: nil)
    assert_not late.call(live: false, days: 1)
    assert late.call(live: false, days: 3)

    travel_to @war.ends_at - 10.minutes
    assert_not late.call(live: true, days: nil)
    travel_to @war.ends_at - 1.minute
    assert late.call(live: true, days: nil)
    assert_not Game::Squads::WarDuelTiming.too_late?(nil, live: true, days: nil, challenged_at: Time.current)
  end
end
