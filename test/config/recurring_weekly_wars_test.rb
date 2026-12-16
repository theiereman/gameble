require "test_helper"

class RecurringWeeklyWarsTest < ActiveSupport::TestCase
  test "the squads are paired by an hourly job in development and production" do
    recurring = YAML.safe_load(Rails.root.join("config/recurring.yml").read, aliases: true)

    %w[development production].each do |env|
      assert_equal({ "class" => "Game::Squads::WeeklyWarsJob", "queue" => "default", "schedule" => "every hour" }, recurring.dig(env, "weekly_wars"), env)
    end
  end
end
