require "test_helper"
require "support/game_packs"
require_relative "../support/squad_wars"

class Game::Squads::WarFiguresTest < ActiveSupport::TestCase
  include GamePacks
  include SquadWars

  setup { build_war }

  test "each duel front and capsule front, per side and per member, comes from the records of the window" do
    finish_war_duel(@ours.first, @theirs.first)
    finish_war_duel(@ours.first, @theirs.last)
    finish_war_duel(@theirs.first, @ours.last)
    open_capsules!(@ours.first, 2, on: @monday + 1.day)
    open_capsules!(@theirs.last, 3, on: @monday + 3.days)

    assert_equal [ 2, 2, 0 ], counters(side_figures(@our_side))
    assert_equal [ 1, 3, 0 ], counters(side_figures(@their_side))
    assert_equal [ 2, 2, 0 ], counters(member_figures(@our_side, @ours.first))
    assert_equal [ 0, 0, 0 ], counters(member_figures(@our_side, @ours.last))
    assert_equal [ 1, 0, 0 ], counters(member_figures(@their_side, @theirs.first))
  end

  test "a special capsule, a draw, a lapsed challenge, a late or early duel and a removed duel count for nobody" do
    other = another_war(@monday - 7.days)
    finish_war_duel(@ours.first, @theirs.first, result: "draw")
    finish_war_duel(@ours.first, @theirs.first, state: "cancelled")
    finish_war_duel(@ours.first, @theirs.first, at: @monday + 7.days)
    finish_war_duel(@ours.first, @theirs.first, at: @monday - 1.second)
    finish_war_duel(@ours.first, @theirs.first, ending: "removed")
    finish_war_duel(@ours.first, @theirs.first, war: nil)
    finish_war_duel(@ours.first, @theirs.first, war: other)
    finish_war_duel(@ours.first, @theirs.first, mode: "practice")
    create_pack(@ours.first, kind: :bonus, opened_at: @monday + 1.day)
    create_pack(@ours.first, opened_at: @monday + 7.days)
    create_pack(@ours.first)

    assert_equal [ [ 0, 0, 0 ], [ 0, 0, 0 ] ], war_figures.map { counters(it) }
  end

  test "a win by absence counts for the seat that won" do
    finish_war_duel(@theirs.first, @ours.first, ending: "absence")

    assert_equal 1, side_figures(@their_side).duels
    assert_equal 0, side_figures(@our_side).duels
  end

  test "a deleted player's rows count for nobody and the member leaves the table" do
    finish_war_duel(@ours.first, @theirs.first)
    open_capsules!(@ours.first, 1, on: @monday + 1.day)
    @ours.first.update!(deleted_at: Time.current, steam_id: nil)

    assert_equal [ 0, 0, 0 ], counters(side_figures(@our_side))
    assert_equal [ @ours.last.id ], side_figures(@our_side).members.map(&:player_id)
  end

  test "a member who left the roster still counts for the side" do
    open_capsules!(@ours.first, 1, on: @monday + 1.day)
    Game::SquadWarMember.where(player_id: @ours.first.id).update_all(left_at: @monday + 2.days)

    assert_equal 1, side_figures(@our_side).capsules
  end
end
