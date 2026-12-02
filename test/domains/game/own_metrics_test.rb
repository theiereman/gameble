require "test_helper"
require_relative "../../support/active_titles"

class Game::OwnMetricsTest < ActiveSupport::TestCase
  include ActiveTitles

  NOW = Time.utc(2026, 12, 9, 12)
  THIS_WEEK = Date.new(2026, 12, 7)

  setup do
    @member = accounts_players(:player)
    Game::Services::KEYS.each do |service|
      Game::Services::GRADES.each { |grade| Game::ServiceThreshold.create!(service:, grade: grade.grade, value: 100 * grade.grade, computed_on: THIS_WEEK) }
    end
  end

  def stand(figures_and_percentiles)
    Game::ServiceStanding.insert_all!(Game::Services::KEYS.map do |service|
      figure, percentile = figures_and_percentiles.fetch(service, [ 0, 0 ])
      { player_id: @member.id, service:, figure:, percentile: }
    end)
  end

  def snapshot(week, percentiles)
    Game::ServiceSnapshot.insert_all!(percentiles.map { |service, percentile| { player_id: @member.id, week_start: week, service:, figure: 1, percentile: } })
  end

  def threshold_snapshot(week, service, grade, value) = Game::ServiceThresholdSnapshot.create!(week_start: week, service:, grade:, value:)

  def metrics = Game::OwnMetrics.for(@member, now: NOW)

  test "a member with no standing is not measured" do
    assert_nil metrics
  end

  test "a graded owner reads the focus service, the next grade's two conditions, a mutation and the evolution" do
    wear_post(@member, service: "archives", grade: 3)
    claim_days(@member, 19, last: Game::DailyBonusClaim.day_of(Time.current) - 1)
    stand("archives" => [ 160, 80 ], "bourse" => [ 150, 40 ], "exploration" => [ 100, 60 ])
    [ 3, 2, 1 ].each { |back| snapshot(THIS_WEEK - 7 * back, "archives" => 70 + back, "bourse" => 30) }

    result = metrics

    assert_equal [ "archives", 3, false, 4 ], [ result.service, result.grade, result.seat_held, result.next_grade ]
    assert_equal [ Game::OwnMetrics::Conditions::Figure, Game::OwnMetrics::Conditions::Days ], result.conditions.map(&:class)
    figure, days = result.conditions
    assert_equal [ 160, 300, 400, nil, false, 240 ], [ figure.figure, figure.current_threshold, figure.next_threshold, figure.rise, figure.met?, figure.missing ]
    assert_equal [ 20, 30, 90, false, 70 ], [ days.days, days.current_floor, days.floor, days.met?, days.missing ]
    assert_equal 0, result.conditions_met
    assert_equal Game::OwnMetrics::Mutation.new("bourse", 4, 150, 400), result.mutation
    assert_equal [ THIS_WEEK - 21, THIS_WEEK - 14, THIS_WEEK - 7 ], result.evolution.weeks
    assert_equal [ 73, 72, 71 ], result.evolution.series["archives"]
    assert_equal [ 30, 30, 30 ], result.evolution.series["bourse"]
    assert_equal [ nil, nil, nil ], result.evolution.series["strategy"]
  end

  test "the focus is the worn service, else the best position, the first service in order on a tie" do
    stand("bourse" => [ 5, 60 ], "exchanges" => [ 5, 60 ], "strategy" => [ 9, 30 ])

    assert_equal [ "bourse", 1, 2 ], metrics.then { [ it.service, it.grade, it.next_grade ] }

    wear_post(@member, service: "strategy", grade: 2)
    assert_equal [ "strategy", 2 ], metrics.then { [ it.service, it.grade ] }
  end

  test "a member with no grade has conditions for grade 2 and no mutation" do
    claim_days(@member, 14)
    stand("exploration" => [ 90, 70 ], "archives" => [ 4, 10 ])

    result = metrics

    assert_equal [ "exploration", 1, 2 ], [ result.service, result.grade, result.next_grade ]
    figure, days = result.conditions
    assert_nil figure.current_threshold
    assert_equal [ 90, 200, 14, nil, 14 ], [ figure.figure, figure.next_threshold, days.days, days.current_floor, days.floor ]
    assert days.met?
    assert_equal 1, result.conditions_met
    assert_nil result.mutation
  end

  test "the threshold's rise is its value in the latest snapshot minus four weeks before" do
    wear_post(@member, service: "archives", grade: 3)
    stand("archives" => [ 160, 80 ])
    threshold_snapshot(THIS_WEEK - 28, "archives", 4, 340)
    threshold_snapshot(THIS_WEEK, "archives", 4, 380)
    threshold_snapshot(THIS_WEEK - 28, "archives", 3, 1)
    threshold_snapshot(THIS_WEEK - 14, "archives", 4, 999)

    assert_equal 40, metrics.conditions.first.rise
  end

  test "there is no rise unless the latest snapshot and the one four weeks before both exist" do
    wear_post(@member, service: "archives", grade: 3)
    stand("archives" => [ 160, 80 ])
    threshold_snapshot(THIS_WEEK, "archives", 4, 380)
    threshold_snapshot(THIS_WEEK - 21, "archives", 4, 350)

    assert_nil metrics.conditions.first.rise
  end

  test "grade 5 has no next conditions and no mutation" do
    wear_post(@member, service: "archives", grade: 5)
    stand("archives" => [ 900, 99 ], "bourse" => [ 50, 10 ])

    result = metrics

    assert result.highest?
    assert_nil result.next_grade
    assert_empty result.conditions
    assert_nil result.mutation
  end

  test "the next grade 5 adds the service's top feat, earned or not" do
    wear_post(@member, service: "exploration", grade: 4)
    stand("exploration" => [ 700, 95 ])

    feat = metrics.conditions.last
    assert_equal [ Game::OwnMetrics::Conditions::Feat, "prospecting_targets_exceeded", nil, false ], [ feat.class, feat.achievement, feat.earned_on, feat.met? ]

    Game::AchievementUnlock.record(@member.id, "prospecting_targets_exceeded", Time.utc(2026, 12, 2, 8))
    feat = metrics.conditions.last
    assert_equal [ Date.new(2026, 12, 2), true ], [ feat.earned_on, feat.met? ]
    assert_equal 3, metrics.conditions.size
  end

  test "the seat is held when the focus service has one this season" do
    wear_post(@member, service: "archives", grade: 3)
    stand("archives" => [ 160, 80 ])
    Game::ServiceSeat.create!(service: "archives", season_number: 1, player_id: @member.id)

    assert metrics.seat_held
  end

  test "the mutation is the closest other service not yet at the next grade, a fraction capped at one" do
    wear_post(@member, service: "archives", grade: 2)
    Game::ServiceGrade.create!(player_id: @member.id, service: "bourse", grade: 3)
    stand("archives" => [ 100, 80 ], "bourse" => [ 400, 90 ], "exchanges" => [ 250, 50 ], "exploration" => [ 250, 50 ], "strategy" => [ 10, 5 ])

    assert_equal Game::OwnMetrics::Mutation.new("exchanges", 3, 250, 300), metrics.mutation
  end

  test "the evolution reads the latest twelve snapshot weeks, ascending, with nil where the member has no row" do
    wear_post(@member, service: "archives", grade: 2)
    stand("archives" => [ 1, 50 ])
    14.times { |back| snapshot(THIS_WEEK - 7 * back, "archives" => 40 + back) unless back == 3 }
    Game::ServiceSnapshot.insert_all!([ { player_id: accounts_players(:moderator).id, week_start: THIS_WEEK - 21, service: "archives", figure: 1, percentile: 1 } ])

    evolution = metrics.evolution

    assert_equal (0..11).map { THIS_WEEK - 7 * (11 - it) }, evolution.weeks
    assert_equal (0..11).map { |index| 11 - index == 3 ? nil : 40 + 11 - index }, evolution.series["archives"]
  end

  test "promotions and top feats fall in their week, once per promotion, and none before the first snapshot" do
    wear_post(@member, service: "archives", grade: 3)
    stand("archives" => [ 160, 80 ])
    snapshot(THIS_WEEK - 14, "archives" => 50)
    snapshot(THIS_WEEK - 7, "archives" => 60)
    announced = Time.utc(2026, 11, 26, 9)
    Game::FeedEntry.record_promotion(player_id: @member.id, service: "archives", grade: 2, now: announced)
    Game::PromotionNotice.create!(player_id: @member.id, service: "archives", grade: 2, created_at: announced + 3600, updated_at: announced)
    Game::PromotionNotice.create!(player_id: @member.id, service: "archives", grade: 3, created_at: Time.utc(2026, 12, 3, 9), updated_at: announced)
    Game::PromotionNotice.create!(player_id: @member.id, service: "bourse", grade: 2, created_at: Time.utc(2026, 11, 1), updated_at: announced)
    Game::AchievementUnlock.record(@member.id, "boosters_5000", Time.utc(2026, 12, 4, 9))
    Game::AchievementUnlock.record(@member.id, "friends_25", Time.utc(2026, 11, 2, 9))

    marks = metrics.evolution.marks

    assert_equal [ [ :promotion, THIS_WEEK - 14, "archives", 2 ], [ :promotion, THIS_WEEK - 7, "archives", 3 ], [ :feat, THIS_WEEK - 7, "archives", nil ] ],
      marks.map { [ it.kind, it.week_start, it.service, it.grade ] }
  end

  test "before the first snapshot the evolution is empty with no marks" do
    wear_post(@member, service: "archives", grade: 3)
    stand("archives" => [ 160, 80 ])
    Game::PromotionNotice.create!(player_id: @member.id, service: "archives", grade: 3, created_at: Time.utc(2026, 12, 3, 9), updated_at: NOW)

    evolution = metrics.evolution

    assert_empty evolution.weeks
    assert_empty evolution.marks
    assert_not evolution.points?
  end
end
