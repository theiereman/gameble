require "application_system_test_case"
require_relative "../support/active_titles"
require_relative "../support/market"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/market/test/support/market_wallets"

# The layout of "Mes indicateurs"; what it says is asserted by its controller test.
class OwnMetricsTest < ApplicationSystemTestCase
  include ActiveTitles
  include MarketSettings
  include MarketWallets
  include SteamSignIn

  PHONE = [ 390, 844 ].freeze
  NARROW_PHONE = [ 320, 700 ].freeze

  setup do
    @owner = accounts_players(:player)
    wear_post(@owner, service: "archives", grade: 3)
    Game::Services::KEYS.each do |service|
      thresholds!(service)
      standing!(@owner, service, figure: service == "archives" ? 160 : 30, percentile: service == "archives" ? 80 : 40)
      4.times { |back| service_snapshot!(@owner, service, week_start: current_week - 7 * back, figure: 1, percentile: (service == "archives" ? 70 : 40) + back) }
    end
    promotion_notice!(@owner, "archives", 3)
    enter_race
    sign_in_browser(@owner.steam_id, locale: :fr)
  end

  def enter_race
    @rival = accounts_players(:moderator)
    @rival.update_columns(persona_name: "Bo")
    claim_bonus_days(@rival, 1)
    give_grade!(@rival, "archives", 3)
    { @rival => 5, @owner => 3 }.each do |player, count|
      complete_sets(player, count, first: 900_000 + player.id * 10, reached_at: 1.hour.ago)
    end
  end

  def box(selector) = evaluate_script("(() => { const r = document.querySelector(#{selector.to_json}).getBoundingClientRect(); return [r.width, r.height]; })()")

  def assert_box_larger_than(selector, width:, height:)
    eventually("#{selector} should be drawn at least #{width} by #{height}") { box(selector).then { |drawn_width, drawn_height| drawn_width > width && drawn_height > height } }
  end

  def assert_no_overflow(selector)
    eventually("#{selector} should not overflow") { !evaluate_script("document.querySelector(#{selector.to_json}).scrollWidth > document.querySelector(#{selector.to_json}).clientWidth") }
    eventually("the page should not scroll sideways") { !evaluate_script("document.documentElement.scrollWidth > window.innerWidth") }
  end

  test "on a phone the condition rows keep their gauge drawn, the tile stacks and nothing overflows the screen" do
    resize_to(*PHONE)

    visit me_path(locale: :fr)

    assert_selector ".own-metrics__condition", count: 2
    assert_box_larger_than ".own-metrics__gauge", width: 100, height: 2
    assert_box_larger_than ".own-metrics .org-place__figures", width: 100, height: 20
    assert_no_overflow ".own-metrics"
  end

  test "at 320 pixels the tile and the rows neither overflow nor cut the figures" do
    resize_to(*NARROW_PHONE)

    visit me_path(locale: :fr)

    assert_selector ".own-metrics .org-place__value", count: 2
    assert_no_overflow ".own-metrics"
    assert_no_overflow ".own-metrics .org-place"
  end

  test "on a desktop the tile puts its two figures beside the post and the gauge is drawn on its row" do
    visit me_path(locale: :fr)

    assert_box_larger_than ".own-metrics__condition:first-child .own-metrics__gauge", width: 100, height: 2
    eventually("the figures should sit to the right of the post") do
      evaluate_script("document.querySelector('.own-metrics .org-place__figures').getBoundingClientRect().left >= document.querySelector('.own-metrics .org-place__post').getBoundingClientRect().right")
    end
  end

  test "on another member's profile the public panel draws the tile and the track and no gauge" do
    visit brother_path(locale: :fr, token: @rival.token)

    assert_selector ".own-metrics .org-place__title"
    assert_selector ".own-metrics__step", count: 6
    assert_no_selector ".own-metrics__gauge"
    assert_no_overflow ".own-metrics"
  end
end
