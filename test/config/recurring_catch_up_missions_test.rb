require "test_helper"

class RecurringCatchUpMissionsTest < ActiveSupport::TestCase
  test "the finished missions are caught up every hour at minute 5 in development and production" do
    recurring = YAML.safe_load(Rails.root.join("config/recurring.yml").read, aliases: true)

    %w[development production].each do |env|
      assert_equal({ "class" => "Game::Missions::CatchUpJob", "queue" => "default", "schedule" => "every hour at minute 5" },
        recurring.dig(env, "catch_up_missions"), env)
    end
  end
end
