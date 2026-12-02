require "test_helper"

class RecurringSnapshotStandingsTest < ActiveSupport::TestCase
  test "the standings are snapshotted every Monday at 2am in development and production, after the 1am grading" do
    recurring = YAML.safe_load(Rails.root.join("config/recurring.yml").read, aliases: true)

    %w[development production].each do |env|
      assert_equal({ "class" => "Game::SnapshotStandingsJob", "queue" => "default", "schedule" => "every monday at 2am" },
        recurring.dig(env, "snapshot_standings"), env)
    end
  end
end
