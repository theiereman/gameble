require "test_helper"
require "support/game_packs"
require_relative "support/mission_records"

# The capsules of finished missions left uncollected at the change: fourteen days to collect them, all in one go.
class Game::WaitingMissionCapsulesTest < ActiveSupport::TestCase
  include GamePacks
  include MissionRecords

  TODAY = Date.new(2027, 1, 13)
  LAST_MONDAY = Date.new(2027, 1, 4)

  setup do
    @player = accounts_players(:player)
    travel_to(TODAY.in_time_zone("UTC") + 15.hours)
  end

  def collect(**) = Game::Missions::CollectWaiting.new(**).call(player: @player)
  def waiting(now: Time.current) = Game::Missions::Panel.call(@player, bank: Game::BankSummary.call(@player, now:), now:).waiting
  def finish_daily(day, rank = 0) = mission_completion!(@player, mission_keys_on(day).fetch(rank), day:)

  def leave_one_of_each
    finish_daily(TODAY - 1)
    mission_completion!(@player, "weekly_capsules", day: LAST_MONDAY)
  end

  def failing_after(draws)
    source = Random.new(1)
    left = draws
    Object.new.tap do |random|
      random.define_singleton_method(:random_number) do |max|
        raise "the draw failed" if (left -= 1).negative?

        source.random_number(max)
      end
    end
  end

  test "one press collects every waiting capsule, each of its own kind, and leaves the mission still running alone" do
    leave_one_of_each
    running = finish_daily(TODAY)
    assert_equal 2, waiting

    packs = collect.value!

    assert_equal [ [ "daily_mission", 3 ], [ "weekly_mission", 3 ] ], packs.map { [ it.kind, it.card_season_ids.size ] }.sort
    assert_equal packs.map(&:id).sort, mission_completions(@player).filter_map(&:pack_id).sort
    assert_nil running.reload.pack_id
    assert_equal [ { player_id: @player.id, pack_ids: packs.map(&:id) } ], game_events(@player, Game::MissionCapsulesCollected).map(&:data)
    assert_equal [ 0, 2 ], [ waiting, Game::BankSummary.call(@player)[:special] ]
  end

  test "when one capsule cannot be drawn none is added, and all of them keep waiting" do
    finish_daily(TODAY - 1, 0)
    finish_daily(TODAY - 1, 1)

    assert_raises(RuntimeError) { collect(random: failing_after(6)) }

    assert_equal [ 0, 2 ], [ mission_pack_count(@player), waiting ]
    assert_empty game_events(@player, Game::MissionCapsulesCollected)
    assert_equal 2, collect.value!.size
  end

  test "with no season published the collection is refused and the capsules keep waiting" do
    leave_one_of_each
    catalog_seasons(:one).update_columns(status: "draft", published_at: nil)

    assert_equal :mission_no_season, collect.failure
    assert_equal [ 0, 2 ], [ mission_pack_count(@player), waiting ]
  end

  {
    "a daily mission of 1 January" => [ Date.new(2027, 1, 1), :day, Time.utc(2027, 1, 2), Time.utc(2027, 1, 16) ],
    "a weekly mission of the week of 4 January" => [ Date.new(2027, 1, 4), :week, Time.utc(2027, 1, 11), Time.utc(2027, 1, 25) ]
  }.each do |name, (period_start, kind, from, gone)|
    test "#{name} waits from #{from.to_fs(:db)} and is gone at #{gone.to_fs(:db)}" do
      key = kind == :day ? mission_keys_on(period_start).first : "weekly_capsules"
      mission_completion!(@player, key, day: period_start)

      assert_equal [ 0, 1, 1, 0 ], [ from - 1.second, from, gone - 1.second, gone ].map { waiting(now: it) }

      travel_to(gone)
      assert_equal :mission_none_waiting, collect.failure
      assert_equal 0, mission_pack_count(@player)

      travel_to(gone - 1.second)
      assert_equal 1, collect.value!.size
    end
  end
end
