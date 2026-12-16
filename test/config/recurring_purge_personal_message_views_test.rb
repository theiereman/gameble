require "test_helper"

class RecurringPurgePersonalMessageViewsTest < ActiveSupport::TestCase
  test "what players saw of the personal messages is purged every day at 4:30am in development and production" do
    recurring = YAML.safe_load(Rails.root.join("config/recurring.yml").read, aliases: true)

    %w[development production].each do |env|
      assert_equal({ "class" => "Game::PurgePersonalMessageViewsJob", "queue" => "default", "schedule" => "every day at 4:30am" },
        recurring.dig(env, "purge_personal_message_views"), env)
    end
  end
end
