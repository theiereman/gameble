require "test_helper"

class RecurringSweepSquadsTest < ActiveSupport::TestCase
  test "the squads are swept every hour in development and production" do
    recurring = YAML.safe_load(Rails.root.join("config/recurring.yml").read, aliases: true)

    %w[development production].each do |env|
      assert_equal({ "class" => "Game::Squads::SweepJob", "queue" => "default", "schedule" => "every hour" }, recurring.dig(env, "sweep_squads"), env)
    end
  end
end
