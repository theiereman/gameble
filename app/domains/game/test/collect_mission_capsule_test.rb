require "test_helper"
require "support/game_packs"
require_relative "support/mission_records"

# Game::Missions::CollectCapsule: one capsule of three cards for a finished mission of the day, and every refusal.
class Game::CollectMissionCapsuleTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GamePacks
  include MissionRecords

  setup do
    @player = accounts_players(:player)
    @day = mission_day("capsules", days: 2)
    @now = @day.in_time_zone("UTC") + 15.hours
    travel_to(@now)
  end

  def collect(mission = "capsules", day: @day)
    Game::Missions::CollectCapsule.new.call(player: @player, mission:, period_start: day)
  end

  def panel = Game::Missions::Panel.call(@player, bank: Game::BankSummary.call(@player))
  def line(key = "capsules") = panel.lines.find { it.key == key }

  test "a finished mission gives one capsule of three cards, none Common, that waits in the special reserve" do
    open_capsules!(@player, 20, on: @day)
    mission_completion!(@player, "capsules", day: @day)

    pack = collect.value!

    assert_predicate pack, :daily_mission?
    assert_equal [ @now, nil, catalog_seasons(:one).id, 3 ], [ pack.available_at, pack.opened_at, pack.season_id, pack.card_season_ids.size ]
    assert_not_includes pack.card_season_ids, catalog_card_seasons(:common_card_one).id
    assert_equal pack.id, mission_completions(@player).sole.pack_id
    assert_equal [ { player_id: @player.id, pack_ids: [ pack.id ] } ], game_events(@player, Game::MissionCapsulesCollected).map(&:data)
    bank = Game::BankSummary.call(@player)
    assert_equal [ 1, "daily_mission" ], bank.values_at(:special, :next_special_kind)
    assert_predicate line, :collected?
  end

  test "the target reached before its record is written: the collection writes it, and the late job adds nothing" do
    open_capsules!(@player, 19, on: @day)
    create_pack(@player)
    Game::OpenPack.new.call(player: @player).value!
    assert_equal 0, mission_completion_count(@player)

    pack = collect.value!
    record_missions

    assert_equal pack.id, mission_completions(@player).sole.pack_id
    assert_equal 1, mission_pack_count(@player)
    assert_empty game_events(@player, Game::MissionCompleted)
  end

  test "a second collection is refused" do
    mission_completion!(@player, "capsules", day: @day)
    collect.value!

    assert_equal :mission_already_collected, collect.failure
    assert_equal 1, mission_pack_count(@player)
  end

  test "a mission under its target, unknown or of another day gives nothing" do
    open_capsules!(@player, 19, on: @day)
    mission_completion!(@player, "capsules", day: @day - 1)

    { [ "capsules", @day ] => :mission_not_finished, [ "nothing", @day ] => :mission_not_running, [ nil, @day ] => :mission_not_running,
      [ "capsules", @day - 1 ] => :mission_not_running, [ "capsules", @day + 1 ] => :mission_not_running,
      [ "capsules", nil ] => :mission_not_running }.each do |(mission, day), refusal|
      assert_equal refusal, collect(mission, day:).failure, [ mission, day ].inspect
    end
    assert_equal 0, mission_pack_count(@player)
    assert_equal [ @day - 1 ], mission_completions(@player).map(&:period_start)
  end

  test "yesterday's line pressed after midnight leaves today's same mission untouched" do
    mission_completion!(@player, "capsules", day: @day)
    travel_to(@now + 1.day)
    open_capsules!(@player, 20, on: @day + 1)

    assert_equal :mission_not_running, collect(day: @day).failure

    assert_equal [ true, false ], [ line.finished?, line.collected? ]
    assert_equal 0, mission_pack_count(@player)
    assert_predicate collect(day: @day + 1), :success?
  end

  test "with no season published the collection is refused and the finished mission waits for the next one" do
    mission_completion!(@player, "capsules", day: @day)
    season = catalog_seasons(:one)
    published_at = season.published_at
    season.update_columns(status: "draft", published_at: nil)

    assert_equal :mission_no_season, collect.failure
    assert_equal [ nil ], mission_completions(@player).map(&:pack_id)
    assert_equal [ true, false ], [ line.finished?, line.collected? ]

    season.update_columns(status: "published", published_at:)
    assert_predicate collect, :success?
  end

  test "the section is done once the daily capsule and every mission's capsule are collected" do
    day = Game::Missions::Day.at(@now)
    day.missions.each do |mission|
      mission_completion!(@player, mission.key, day: @day)
      collect(mission.key).value!
    end
    assert_not_predicate panel, :done?

    Game::CollectDailyBonus.new.call(player: @player).value!
    assert_predicate panel, :done?
    assert_equal @day.next_day.in_time_zone("UTC"), panel.ends_at
  end
end
