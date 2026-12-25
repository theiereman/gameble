require "test_helper"
require_relative "support/lanes_duels"
require_relative "support/squad_wars"
require_relative "support/mission_records"
require_relative "support/duel_endings"

# The duel missions: a duel between two players counts for both once it ends on points, whatever its result.
class Game::MissionDuelsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels
  include SquadWars
  include MissionRecords
  include DuelEndings

  setup do
    @day = mission_day("duel", "weekly_duels")
    travel_to(morning)
    befriended_with_decks
  end

  def morning(day = @day) = day.in_time_zone("UTC") + 9.hours

  def assert_duel_mission(finished, *players)
    players.each { assert_equal finished ? "1 / 1" : "0 / 1", mission_progress(it, "duel") }
    record_missions
    players.each { assert_equal finished ? [ [ "duel", @day ] ] : [], mission_completions(it).map { |row| [ row.mission, row.period_start ] } }
  end

  [ false, true ].product(%i[challenger opponent draw]).each do |deferred, winner|
    test "a #{deferred ? "deferred" : "live"} duel ended on points with the result #{winner} finishes the mission of both players" do
      end_on_points(duel_of(:lanes, deferred:), winner:)

      assert_duel_mission(true, @lea, @hugo)
    end
  end

  test "a deferred duel counts on the day it ends, not on the one it began" do
    duel = duel_of(:lanes, deferred: true)
    began = Time.current
    @day = mission_day("duel", from: @day + 1)
    travel_to(morning)
    end_on_points(duel, winner: :opponent)

    assert_equal "0 / 1", mission_progress(@lea, "duel", now: began)
    assert_duel_mission(true, @lea, @hugo)
  end

  test "a squad war's duel counts like any other against a player" do
    build_war(starts_at: @day.beginning_of_week.in_time_zone("UTC"))
    duel = duel_of(:lanes)
    move_into_war(duel, challenger: @ours.first, opponent: @theirs.first)
    end_on_points(Game::Duel.find(duel.id), winner: :challenger)

    assert_duel_mission(true, @ours.first, @theirs.first)
  end

  %i[absence removed].each do |ending|
    test "a duel ended by #{ending} counts for neither player" do
      assert_no_enqueued_jobs(only: Game::Missions::CompleteJob) do
        end_through_steps(duel_of(:lanes), ending:, winner: :challenger)
      end

      assert_duel_mission(false, @lea, @hugo)
      [ @lea, @hugo ].each { assert_equal "0 / 5", mission_progress(it, "weekly_duels") }
    end
  end

  test "a practice duel does not count as a duel against a player" do
    end_on_points(start_practice(@lea), winner: :challenger)

    assert_equal "0 / 1", mission_progress(@lea, "duel")
  end

  test "a duel already counted stays so once the opponent's account is gone" do
    duel = duel_of(:lanes)
    end_on_points(duel, winner: :challenger)
    Game::DuelSeat.where(duel_id: duel.id, player_id: @hugo.id).update_all(player_id: nil)

    assert_equal "1 / 1", mission_progress(@lea, "duel")
  end

  test "a duel enqueues one job per player for the day and the week together, and none when neither asks for one" do
    end_on_points(duel_of(:lanes), winner: :challenger)
    assert_equal [ @lea.id, @hugo.id ].sort, mission_completion_jobs.map { it["arguments"].first }.sort

    clear_enqueued_jobs
    travel_to(morning(mission_day_without("duel", "weekly_duels", from: @day)))
    end_on_points(duel_of(:lanes, deferred: true), winner: :challenger)
    assert_empty mission_completion_jobs
  end

  test "five duels against the same player, whatever their results, finish the week's mission of both" do
    ended = Array.new(5) do |index|
      assert_equal "#{index} / 5", mission_progress(@lea, "weekly_duels")
      duel_of(:lanes, deferred: true).tap { |duel| record_missions { end_on_points(duel, winner: %i[challenger opponent draw][index % 3]) } }
    end

    [ @lea, @hugo ].each do |player|
      assert_equal [ "5 / 5", "1 / 1" ], [ mission_progress(player, "weekly_duels"), mission_progress(player, "duel") ]
      assert_equal [ [ @day.beginning_of_week(:monday), Game::Duel.find(ended.last.id).ended_at ] ],
        mission_completions(player).where(mission: "weekly_duels").pluck(:period_start, :completed_at)
      assert_equal [ @day ], mission_completions(player).where(mission: "duel").pluck(:period_start)
    end
  end
end
