require "application_system_test_case"
require_relative "../support/active_titles"
require_relative "../support/steam_sign_in"

# The owner's own-metrics panel on their profile: drawn by the browser from
# server-rendered HTML, on a desktop and on a phone.
class OwnMetricsTest < ApplicationSystemTestCase
  include ActiveTitles
  include SteamSignIn

  PHONE = [ 390, 844 ].freeze

  setup do
    @owner = accounts_players(:player)
    week = Game::WeeklyGoal.week_start(Time.current)
    wear_post(@owner, service: "archives", grade: 3)
    Game::Services::KEYS.each do |service|
      Game::Services::GRADES.each { |grade| Game::ServiceThreshold.create!(service:, grade: grade.grade, value: 100 * grade.grade, computed_on: Date.current) }
      Game::ServiceStanding.create!(player_id: @owner.id, service:, figure: service == "archives" ? 160 : 30, percentile: service == "archives" ? 80 : 40)
      4.times { |back| Game::ServiceSnapshot.create!(player_id: @owner.id, week_start: week - 7 * back, service:, figure: 1, percentile: (service == "archives" ? 70 : 40) + back) }
    end
    Game::ServiceThresholdSnapshot.create!(week_start: week - 28, service: "archives", grade: 4, value: 360)
    Game::ServiceThresholdSnapshot.create!(week_start: week, service: "archives", grade: 4, value: 400)
    Game::PromotionNotice.create!(player_id: @owner.id, service: "archives", grade: 3, created_at: Time.current)
    sign_in_browser(@owner.steam_id, locale: :fr)
  end

  def box(selector) = evaluate_script("(() => { const r = document.querySelector(#{selector.to_json}).getBoundingClientRect(); return [r.width, r.height]; })()")

  test "the owner reads the career, the gauges with their rise, the mutation and the evolution on Moi" do
    visit me_path(locale: :fr)

    within(".own-metrics") do
      assert_selector ".own-metrics__kicker", text: "MES INDICATEURS", match: :first
      assert_selector ".own-metrics__track > li", count: 6
      assert_selector ".own-metrics__card", count: 3
      assert_selector "svg[role=meter]", count: 2
      assert_selector ".own-metrics__rise", text: "▲ 40 en 4 semaines"
      assert_selector ".own-metrics__big--text", text: "Bourse"
      assert_selector ".own-metrics__marks li", text: "promotion, Archiviste"
    end
    width, height = box(".own-metrics__gauge")
    assert_operator width, :>, 100
    assert_operator height, :>, 20
    width, height = box(".own-metrics__chart")
    assert_operator width, :>, 100
    assert_operator height, :>, 50
    assert_equal 0, evaluate_script("document.querySelectorAll('.own-metrics [style]').length")
  end

  test "on a phone the cards stack in one column and nothing overflows the screen" do
    resize_to(*PHONE)

    visit me_path(locale: :fr)

    assert_selector ".own-metrics__card", count: 3
    columns = evaluate_script("getComputedStyle(document.querySelector('.own-metrics__cards')).gridTemplateColumns.split(' ').length")
    assert_equal 1, columns
    assert_equal false, evaluate_script("document.documentElement.scrollWidth > window.innerWidth")
    assert_equal false, evaluate_script("document.querySelector('.own-metrics').scrollWidth > document.querySelector('.own-metrics').clientWidth")
  end

  test "a visitor on the owner's public page sees no indicators" do
    visit brother_path(locale: :fr, token: @owner.token)
    assert_selector ".own-metrics"

    page.driver.browser.manage.delete_all_cookies
    visit brother_path(locale: :fr, token: @owner.token)

    assert_selector ".profile"
    assert_no_selector ".own-metrics"
  end
end
