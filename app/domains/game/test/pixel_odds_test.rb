require "test_helper"

# The Pixel capsule's odds between the top table and the standard capsule's, and the Paris-clock gauge that picks the point.
class Game::PixelOddsTest < ActiveSupport::TestCase
  Clock = Game::DailyPixel::Clock

  DAY = Date.new(2026, 12, 15)

  def paris(*parts) = ActiveSupport::TimeZone["Europe/Paris"].local(*parts).utc

  test "at the top there is no Common and the other tiers hold 65, 25, 7 and 3 percent" do
    assert_equal({ 2 => 6_500, 3 => 2_500, 4 => 700, 5 => 300 }, Game::PixelOdds.at(10_000))
    assert_equal Game::DrawOdds::PIXEL_TOP, Game::PixelOdds.at(10_000)
  end

  test "at the floor the odds are the standard capsule's" do
    assert_equal Game::DrawOdds::REGULAR, Game::PixelOdds.at(0)
  end

  test "every gauge gives five weights that sum to the draw's total, none negative" do
    (0..10_000).step(37).to_a.push(10_000, 5_000, 2_500, 7_500, 1).each do |gauge|
      odds = Game::PixelOdds.at(gauge)

      assert_equal Game::DrawOdds::TOTAL, odds.values.sum, gauge
      assert odds.values.all? { it >= 0 }, gauge
      assert_empty odds.keys - (1..5).to_a
    end
  end

  test "a gauge outside the range is held to it" do
    assert_equal Game::PixelOdds.at(10_000), Game::PixelOdds.at(12_000)
    assert_equal Game::PixelOdds.at(0), Game::PixelOdds.at(-5)
  end

  test "the odds slide from the standard table to the top one" do
    middle = Game::PixelOdds.at(5_000)

    assert_equal Game::DrawOdds::TOTAL, middle.values.sum
    assert_equal 3_800, middle.fetch(1)
    assert_equal 4_200, middle.fetch(2)
    assert_operator Game::PixelOdds.at(7_500).fetch(5), :>, middle.fetch(5)
  end

  test "the gauge is the top before 7:00, half at 14:00, the floor from 21:00" do
    {
      paris(2026, 12, 15, 0, 0) => 10_000, paris(2026, 12, 15, 6, 59) => 10_000, paris(2026, 12, 15, 7, 0) => 10_000,
      paris(2026, 12, 15, 14, 0) => 5_000, paris(2026, 12, 15, 21, 0) => 0, paris(2026, 12, 15, 23, 59) => 0
    }.each { |now, gauge| assert_equal gauge, Clock.gauge(now, DAY, 0), now }
  end

  test "each miss lowers the gauge by a quarter, and never below nothing" do
    assert_equal 5_000, Clock.gauge(paris(2026, 12, 15, 7, 0), DAY, 2)
    assert_equal 5_000, Clock.gauge(paris(2026, 12, 15, 14, 0), DAY, 0)
    assert_equal 2_500, Clock.gauge(paris(2026, 12, 15, 14, 0), DAY, 1)
    assert_equal 0, Clock.gauge(paris(2026, 12, 15, 14, 0), DAY, 2)
    assert_equal 0, Clock.gauge(paris(2026, 12, 15, 8, 0), DAY, 4)
    assert_equal 0, Clock.gauge(paris(2026, 12, 15, 6, 0), DAY, 9)
  end

  test "a later Paris date than the puzzle's counts as 24:00" do
    assert_equal 0, Clock.gauge(paris(2026, 12, 16, 0, 5), DAY, 0)
    assert_equal 0, Clock.gauge(paris(2026, 12, 16, 7, 0), DAY, 0)
  end

  test "the wall clock gives the same gauge on the days the clocks change" do
    [ Date.new(2027, 3, 28), Date.new(2026, 10, 25) ].each do |date|
      assert_equal 10_000, Clock.gauge(paris(date.year, date.month, date.day, 6, 59), date, 0), date
      assert_equal 5_000, Clock.gauge(paris(date.year, date.month, date.day, 14, 0), date, 0), date
      assert_equal 0, Clock.gauge(paris(date.year, date.month, date.day, 21, 0), date, 0), date
      assert_equal 5_000, Clock.gauge(paris(date.year, date.month, date.day, 7, 0), date, 2), date
    end
  end
end
