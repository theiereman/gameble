require "test_helper"
require "support/game_packs"
require_relative "support/mission_records"

# Game::Missions::CollectCapsule: one capsule of three cards for a finished mission of the day or the week, and every refusal.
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
  def line(key = "capsules") = mission_line(panel, key)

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

  test "the day's section is done once the daily capsule and every mission's capsule are collected" do
    day = Game::Missions::Day.at(@now)
    day.missions.each do |mission|
      mission_completion!(@player, mission.key, day: @day)
      collect(mission.key).value!
    end
    assert_not_predicate panel.day, :done?

    Game::CollectDailyBonus.new.call(player: @player).value!
    assert_equal [ true, false ], [ panel.day.done?, panel.week.done? ]
    assert_equal @day.next_day.in_time_zone("UTC"), panel.day.ends_at
  end

  test "a finished weekly mission gives one capsule of its own kind, three cards with an Epic or better, from the special reserve" do
    mission_completion!(@player, "weekly_capsules", day: monday)

    pack = collect("weekly_capsules", day: monday).value!

    assert_predicate pack, :weekly_mission?
    assert_equal [ @now, nil, catalog_seasons(:one).id, 3 ], [ pack.available_at, pack.opened_at, pack.season_id, pack.card_season_ids.size ]
    assert_not_includes pack.card_season_ids, catalog_card_seasons(:common_card_one).id
    assert_equal pack.id, mission_completions(@player).sole.pack_id
    assert_equal [ { player_id: @player.id, pack_ids: [ pack.id ] } ], game_events(@player, Game::MissionCapsulesCollected).map(&:data)
    assert_equal [ 1, "weekly_mission" ], Game::BankSummary.call(@player).values_at(:special, :next_special_kind)
    assert_equal :mission_already_collected, collect("weekly_capsules", day: monday).failure
    assert_equal 1, mission_pack_count(@player)
  end

  test "a weekly mission reached before its record is written is recorded on its Monday by the collection" do
    open_capsules!(@player, 350, on: monday)

    pack = collect("weekly_capsules", day: monday).value!

    assert_equal [ [ "weekly_capsules", monday, pack.id ] ], mission_completions(@player).pluck(:mission, :period_start, :pack_id)
  end

  test "a weekly mission under its target, of another week, off its Monday or out of its turn gives nothing" do
    open_capsules!(@player, 349, on: monday)
    mission_completion!(@player, "weekly_capsules", day: monday - 7)
    resting = %w[weekly_friends weekly_duels].without(*week_mission_keys_on(monday)).sole

    { [ "weekly_capsules", monday ] => :mission_not_finished, [ "weekly_capsules", monday - 7 ] => :mission_not_running,
      [ "weekly_capsules", monday + 7 ] => :mission_not_running, [ "weekly_capsules", monday + 1 ] => :mission_not_running,
      [ resting, monday ] => :mission_not_running }.each do |(mission, day), refusal|
      assert_equal refusal, collect(mission, day:).failure, [ mission, day ].inspect
    end
    assert_equal 0, mission_pack_count(@player)
  end

  test "with no season published a weekly collection is refused and its mission keeps waiting" do
    mission_completion!(@player, "weekly_capsules", day: monday)
    catalog_seasons(:one).update_columns(status: "draft", published_at: nil)

    assert_equal :mission_no_season, collect("weekly_capsules", day: monday).failure
    assert_equal [ true, false ], [ line("weekly_capsules").finished?, line("weekly_capsules").collected? ]
  end

  test "the week's section is done once its two capsules are collected, whatever the day's, and ends on the next Monday" do
    week_mission_keys_on(monday).each do |mission|
      assert_not_predicate panel.week, :done?
      mission_completion!(@player, mission, day: monday)
      collect(mission, day: monday).value!
    end

    assert_equal [ false, true ], [ panel.day.done?, panel.week.done? ]
    assert_equal 7.days.after(monday.in_time_zone("UTC")), panel.week.ends_at
  end

  test "a thousand weekly capsules each hold an Epic or better and no Common" do
    tiers = (1..5).to_h { [ it, [ it ] ] }
    pool = Game::DrawPool::Snapshot.new(key: nil, season_id: nil, tiers:, tier_by_id: (1..5).to_h { [ it, it ] })
    random = Random.new(652)
    capsules = Array.new(1_000) { Game::Missions::Capsules.cards(:weekly_mission, pool:, random:) }

    assert_equal [ 3 ], capsules.map(&:size).uniq
    assert capsules.all? { |cards| cards.max >= 4 && cards.min > 1 }
  end

  def monday = @day.beginning_of_week(:monday)
end
