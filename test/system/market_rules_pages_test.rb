require "application_system_test_case"
require_relative "../support/market"
require_relative "../../app/domains/market/test/support/market_records"

class MarketRulesPagesTest < ApplicationSystemTestCase
  include MarketSettings
  include MarketRecords

  PHONE = [ 390, 844 ].freeze

  setup { delete_market_settings! }

  test "on a phone the market table of Comment ça marche fits the page" do
    window = page.driver.browser.manage.window
    original = window.size
    window.resize_to(*PHONE)
    open_market!(first_opened_at: Time.current)

    visit how_it_works_path(locale: :en)

    assert_selector "[data-market='rarities'] tbody tr", count: 5
    eventually("the market table fits the page") { page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth") }
  ensure
    window.resize_to(*original) if original
  end
end
