require "test_helper"

class RecurringGradeMembersTest < ActiveSupport::TestCase
  test "the members are graded every night in development and production" do
    recurring = YAML.safe_load(Rails.root.join("config/recurring.yml").read, aliases: true)

    %w[development production].each do |env|
      assert_equal({ "class" => "Game::GradeMembersJob", "queue" => "default", "schedule" => "every day at 1am" },
        recurring.dig(env, "grade_members"), env)
    end
  end
end
