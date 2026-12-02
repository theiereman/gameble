require "test_helper"
require_relative "../support/live_duels"
require_relative "../support/rake_tasks"

# game:end_version_one_duels: ends the open version-1 duels once; a finished one and a version-2 one stay as they are.
class EndVersionOneDuelsTaskTest < ActiveSupport::TestCase
  include LiveDuels
  include RakeTasks

  setup do
    rake_task("game:end_version_one_duels")
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    complete_deck(@lea, "Lea")
    complete_deck(@hugo, "Hugo")
  end

  def run_task = capture_io { rake_task("game:end_version_one_duels").execute }.first

  test "ends the open version-1 duels, leaves the others and changes nothing on a rerun" do
    active = start_duel(@lea, @hugo)
    finished = Game::Duel.create!(state: "finished", rules_version: 1, result: "draw", started_at: 1.hour.ago, ended_at: Time.current,
      first_caller: "challenger", challenger_cards: [], opponent_cards: [], challenger_draw_order: [], opponent_draw_order: [])
    Game::DuelSeat.create!(duel: finished, role: "challenger", player_id: nil, status: "left")
    Game::DuelSeat.create!(duel: finished, role: "opponent", player_id: nil, status: "left")

    assert_match(/1 open version-1/, run_task)

    assert_equal "cancelled", active.reload.state
    assert_equal [ "finished", "draw" ], [ finished.reload.state, finished.result ]
    assert_match(/0 open version-1/, run_task)
    assert_equal "cancelled", active.reload.state
  end

  test "a finished version-1 duel is still listed by the history reader" do
    duel = Game::Duel.create!(state: "finished", rules_version: 1, result: "challenger", started_at: 1.hour.ago, ended_at: Time.current,
      first_caller: "challenger", challenger_cards: [], opponent_cards: [], challenger_draw_order: [], opponent_draw_order: [])
    Game::DuelSeat.create!(duel:, role: "challenger", player_id: @lea.id, status: "left")
    Game::DuelSeat.create!(duel:, role: "opponent", player_id: @hugo.id, status: "left")

    run_task

    assert_equal "finished", duel.reload.state
    assert_equal [ duel.token ], Game::RecentDuels.call(@lea).map(&:token)
  end
end
