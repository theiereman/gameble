ENV["RAILS_ENV"] ||= "test"
# Time.now + n.days advances the wall clock in the system zone, so a daylight
# saving change within a test's window would shift it by an hour off CI's UTC.
ENV["TZ"] = "UTC"
require_relative "../config/environment"
require "rails/test_help"

# Build the Vite assets once, here, before the parallel workers fork. With
# autoBuild, workers that each find the build stale rebuild it at the same
# time, and one empties the output while another reads the manifest.
abort "Vite build failed: see log/test.log" unless ViteRuby.commands.build

require_relative "../app/domains/steam/test/support/steam_network_block"
require_relative "../app/domains/game/test/support/draw_pool_isolation"
require_relative "../app/domains/market/test/support/wanted_refresh_isolation"

# Blocked here, before the parallel workers fork.
SteamNetworkBlock.install
# Nor does a card's art fetch (ShareImageArt stubs it).
CardShareImage::Art.adapter = [ :test, Faraday::Adapter::Test::Stubs.new ]

require_relative "../app/domains/catalog/test/support/rated_cards"
require_relative "support/get_enqueue_guard"
require_relative "support/html_fixtures"

GetEnqueueGuard.install

module ActiveSupport
  class TestCase
    include RatedCards
    include DrawPoolIsolation
    include WantedRefreshIsolation
    include HtmlFixtures

    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    setup { reset_draw_pool! }

    setup { GetEnqueueGuard.reset }
    teardown do
      assert_empty GetEnqueueGuard.violations, "a GET enqueued a job outside GetEnqueueGuard::ALLOWED_JOBS"
    end

    # Cleared before a test's teardown, which may delete the players they name.
    def before_teardown
      super
      forget_pending_wanted_refreshes unless use_transactional_tests
    end

    # Add more helper methods to be used by all tests here...
  end
end
