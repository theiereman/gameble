require "test_helper"
require "support/game_packs"
require_relative "../../accounts/test/support/player_records"
require_relative "support/daily_bonuses"
require_relative "support/mission_records"

# The missions' completion rates: the finishers of each day and week among the players active in the thirty days up to it.
class Game::MissionCompletionFiguresTest < ActiveSupport::TestCase
  include GamePacks
  include PlayerRecords
  include DailyBonuses
  include MissionRecords

  TODAY = Date.new(2027, 1, 13)
  MONDAY = Date.new(2027, 1, 11)

  def figures(now: TODAY.in_time_zone("UTC") + 15.hours, **) = Game::Missions::CompletionFigures.call(now:, **)
  def row(rows, date, mission) = rows.find { it.date == date }.missions.find { it.key == mission }

  def active_players(count, day: TODAY - 3)
    Array.new(count) { |number| stranger(number).tap { |player| record_daily_bonus_claim(player, day:, pack: create_pack(player, kind: :bonus)) } }
  end

  test "four active players of whom three finished make 75 %, and a finished mission counts even uncollected" do
    players = active_players(4)
    mission = mission_keys_on(TODAY).first
    players.first(3).each_with_index do |player, index|
      pack = create_pack(player, kind: :daily_mission) if index.positive?
      mission_completion!(player, mission, day: TODAY, pack:)
      mission_completion!(player, "weekly_capsules", day: MONDAY)
    end

    [ row(figures.days, TODAY, mission), row(figures.weeks, MONDAY, "weekly_capsules") ].each do |line|
      assert_equal 3, line.finished, line.key
      assert_in_delta 75.0, line.share
    end
    assert_equal [ 4, 4 ], [ figures.days.first.active, figures.weeks.first.active ]
    assert_equal [ 0, 0.0 ], row(figures.days, TODAY, mission_keys_on(TODAY).last).then { [ it.finished, it.share ] }
  end

  test "a finished mission dropped after its fourteen days of waiting still counts" do
    player = active_players(1, day: TODAY - 15).first
    mission = mission_keys_on(TODAY - 15).first
    mission_completion!(player, mission, day: TODAY - 15)

    assert_empty Game::MissionCompletion.waiting(player.id, TODAY.in_time_zone("UTC") + 15.hours)
    assert_equal 1, row(figures.days, TODAY - 15, mission).finished
  end

  test "a finisher who is not an active player is left out of both figures" do
    active, idle = active_players(1).first, stranger(50)
    mission = mission_keys_on(TODAY).first
    [ active, idle ].each { mission_completion!(it, mission, day: TODAY) }

    assert_equal [ 1, 1 ], [ figures.days.first.active, row(figures.days, TODAY, mission).finished ]
  end

  test "with nobody active the period shows zero and no share" do
    forget_daily_bonus_claims!

    assert_equal [ 0 ], figures.days.map(&:active).uniq
    assert_equal [ [ 0, nil ] ], figures.days.flat_map(&:missions).map { [ it.finished, it.share ] }.uniq
  end

  test "a player counts as active from the day of the claim, not on the days before it" do
    forget_daily_bonus_claims!
    active_players(1, day: TODAY - 1)

    assert_equal [ 1, 1, 0 ], figures.days.first(3).map(&:active)
  end

  test "each day and each week keeps its own missions" do
    figures.days.each { |day| assert_equal mission_keys_on(day.date), day.missions.map(&:key), day.date.to_s }
    figures.weeks.each { |week| assert_equal week_mission_keys_on(week.date), week.missions.map(&:key), week.date.to_s }
  end

  test "the figures start with the missions themselves: the days on their first one, the weeks on their first Monday" do
    assert_equal [ TODAY, Date.new(2026, 12, 25) ], figures.days.map(&:date).values_at(0, -1)
    assert_equal [ MONDAY, Date.new(2027, 1, 4), Date.new(2026, 12, 28), Date.new(2026, 12, 21) ], figures.weeks.map(&:date)
  end

  test "three days after a midweek start there are the three days past, the current one and one week, and later no more than thirty and eight" do
    wednesday = Date.new(2027, 2, 3)
    early = figures(now: (wednesday + 3).in_time_zone("UTC") + 1.hour, first_day: wednesday, first_week: wednesday - 2)
    late = figures(now: Time.utc(2027, 6, 1))

    assert_equal [ 4, 1 ], [ early.days.size, early.weeks.size ]
    assert_equal [ 30, 8 ], [ late.days.size, late.weeks.size ]
  end
end
