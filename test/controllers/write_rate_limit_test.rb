require "test_helper"
require_relative "../support/counting_rate_limit"

# Every request that writes shares one default limit per player or address, so an endpoint
# without a limit of its own is still throttled.
class WriteRateLimitTest < ActionDispatch::IntegrationTest
  include CountingRateLimit

  def write_posts(count, **options)
    count.times { post motion_path(locale: :en), params: { reduced: "on" }, **options }
  end

  test "a player's sixty-first write in a minute is sent back with a notice, on an endpoint with no limit of its own" do
    with_counting_rate_limit(MotionsController) do
      write_posts(ApplicationController::WRITES_PER_MINUTE)
      assert_redirected_to home_path(locale: :en)
      assert_nil flash[:alert]

      write_posts(1, headers: { "Referer" => settings_url(locale: :en) })

      assert_redirected_to settings_path(locale: :en)
      assert_equal "Too many changes in a minute. Try again in a moment.", flash[:alert]
    end
  end

  test "a throttled write asked in JSON answers the throttled code" do
    with_counting_rate_limit(MotionsController) do
      write_posts(ApplicationController::WRITES_PER_MINUTE + 1, headers: { "Accept" => "application/json" })

      assert_response :too_many_requests
      assert_equal "throttled", response.parsed_body.dig("error", "code")
      assert_equal "Too many changes in a minute. Try again in a moment.", response.parsed_body.dig("error", "message")
    end
  end

  test "reading is never limited by it" do
    with_counting_rate_limit(MotionsController) do
      write_posts(ApplicationController::WRITES_PER_MINUTE)
      (ApplicationController::WRITES_PER_MINUTE + 1).times { get home_path(locale: :en) }
      assert_response :success
    end
  end
end
