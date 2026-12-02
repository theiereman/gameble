require "application_system_test_case"
require_relative "../support/active_titles"
require_relative "../support/market"
require_relative "../support/steam_sign_in"

class OwnMetricsTest < ApplicationSystemTestCase
  include ActiveTitles
  include MarketSettings
  include SteamSignIn

  PHONE = [ 390, 844 ].freeze
  NARROW_PHONE = [ 320, 700 ].freeze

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
    enter_race
    sign_in_browser(@owner.steam_id, locale: :fr)
  end

  def enter_race
    rival = accounts_players(:moderator)
    rival.update_columns(persona_name: "Bo")
    claim_days(rival, 1)
    Game::ServiceGrade.create!(player_id: rival.id, service: "archives", grade: 3)
    { rival => 5, @owner => 3 }.each do |player, count|
      Game::SetTier.insert_all!(Array.new(count) { { player_id: player.id, set_id: 900_000 + player.id * 10 + it, tier: "complete", reached_by: "trade", reached_at: 1.hour.ago } })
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
    rival = accounts_players(:moderator)
    [ @owner, rival ].each { Game::ServiceGrade.create!(player_id: it.id, service: "bourse", grade: 3) }
    Game::PlayerState.where(player_id: @owner.id).update_all(worn_service: "bourse")
    settings = open_market!
    { @owner => owner_turnover, rival => rival_turnover }.each do |player, amount|
      Game::Market::LedgerEntry.create!(player_id: player.id, kind: "sale", available_delta: amount, settings_id: settings.id, created_at: 1.hour.ago)
    end
  end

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
    assert_box_larger_than ".own-metrics__gauge", width: 100, height: 20
    assert_box_larger_than ".own-metrics__chart", width: 100, height: 50
    assert_no_selector ".own-metrics [style]", visible: :all
  end

  test "on a phone the cards stack in one column and nothing overflows the screen" do
    resize_to(*PHONE)

    visit me_path(locale: :fr)

    assert_selector ".own-metrics__card", count: 3
    eventually("the cards should stack in one column") { evaluate_script("getComputedStyle(document.querySelector('.own-metrics__cards')).gridTemplateColumns.split(' ').length") == 1 }
    assert_no_overflow ".own-metrics"
  end

  test "the race card lists the number one and the owner with their bars on a desktop" do
    visit me_path(locale: :fr)

    within(".own-metrics__race") do
      assert_selector ".own-metrics__kicker", text: "COURSE AU COMITÉ, ARCHIVES"
      assert_selector ".own-metrics__racer", count: 2
      assert_selector ".own-metrics__racer--me .own-metrics__racer-name", text: "Vous"
      assert_selector ".own-metrics__status", text: "Bo a 2 sets complétés d'avance sur vous."
    end
    assert_box_larger_than ".own-metrics__racer--me .own-metrics__bar", width: 50, height: 2
    assert_no_selector ".own-metrics__race [style]", visible: :all
  end

  test "on a phone the race rows put the bar under the name and nothing overflows" do
    resize_to(*PHONE)

    visit me_path(locale: :fr)

    assert_selector ".own-metrics__racer", count: 2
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

  test "a visitor on the owner's public page sees no indicators" do
    visit brother_path(locale: :fr, token: @owner.token)
    assert_selector ".own-metrics"

    Capybara.using_session("visitor") do
      visit brother_path(locale: :fr, token: @owner.token)

      assert_selector ".profile"
      assert_no_selector ".own-metrics"
    end
  end
end
