require "test_helper"

class DailyPixelLaunchTest < ActiveSupport::TestCase
  def launching_on(date)
    original = Rails.configuration.x.daily_pixel.launch_on
    Rails.configuration.x.daily_pixel.launch_on = date
    yield
  ensure
    Rails.configuration.x.daily_pixel.launch_on = original
  end

  test "without a launch date every day is open" do
    launching_on(nil) do
      assert Game::DailyPixel::Launch.open?(Date.new(2020, 1, 1))
      assert_not Game::DailyPixel::Launch.pending?(Time.utc(2020, 1, 1))
    end
  end

  test "a day opens on the launch date and stays closed before it, by UTC date" do
    launching_on(Date.new(2026, 12, 17)) do
      assert_not Game::DailyPixel::Launch.open?(Date.new(2026, 12, 16))
      assert Game::DailyPixel::Launch.open?(Date.new(2026, 12, 17))
      assert Game::DailyPixel::Launch.pending?(Time.utc(2026, 12, 16, 23, 59))
      assert_not Game::DailyPixel::Launch.pending?(Time.utc(2026, 12, 17, 0, 0))
    end
  end
end
