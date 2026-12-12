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

  def race_in_bourse(owner_turnover:, rival_turnover:)
    [ @owner, @rival ].each { give_grade!(it, "bourse", 3) }
    wear_service!(@owner, "bourse")
    settings = open_market!
    { @owner => owner_turnover, @rival => rival_turnover }.each do |player, amount|
      ledger_line!(player, "sale", available: amount, settings:, at: 1.hour.ago)
    end
  end

  test "on a phone the cards stack in one column with their charts drawn, and nothing overflows the screen" do
    resize_to(*PHONE)

    visit me_path(locale: :fr)

    assert_selector ".own-metrics__card", count: 3
    eventually("the cards should stack in one column") { evaluate_script("getComputedStyle(document.querySelector('.own-metrics__cards')).gridTemplateColumns.split(' ').length") == 1 }
    assert_box_larger_than ".own-metrics__gauge", width: 100, height: 20
    assert_box_larger_than ".own-metrics__chart", width: 100, height: 50
    assert_no_overflow ".own-metrics"
  end

  test "on a phone the race rows put the bar under the name and nothing overflows" do
    resize_to(*PHONE)

    visit me_path(locale: :fr)

    assert_selector ".own-metrics__racer", count: 2
    assert_box_larger_than ".own-metrics__racer--me .own-metrics__bar", width: 50, height: 2
    eventually("the bar should sit under the name") do
      evaluate_script("(() => { const row = document.querySelector('.own-metrics__racer'); return row.querySelector('.own-metrics__bar').getBoundingClientRect().top >= row.querySelector('.own-metrics__racer-name').getBoundingClientRect().bottom; })()")
    end
    assert_no_overflow ".own-metrics__race"
  end

  test "at 320 pixels a long turnover figure wraps under the name and neither overflows nor crushes it" do
    race_in_bourse(owner_turnover: 987_654_321, rival_turnover: 1_234_567_890)
    resize_to(*NARROW_PHONE)

    visit me_path(locale: :fr)

    assert_selector ".own-metrics__racer-figure", text: "PiCoins", count: 2
    eventually("each figure should sit inside its row and under the name") do
      evaluate_script(<<~JS)
        [...document.querySelectorAll('.own-metrics__racer')].every((row) => {
          const box = row.getBoundingClientRect();
          const figure = row.querySelector('.own-metrics__racer-figure').getBoundingClientRect();
          const name = row.querySelector('.own-metrics__racer-name').getBoundingClientRect();
          return figure.right <= box.right + 0.5 && figure.left >= box.left && figure.top >= name.bottom && name.width > 80;
        })
      JS
    end
    assert_no_overflow ".own-metrics__race"
  end
end
