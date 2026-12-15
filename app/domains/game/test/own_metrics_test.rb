require "test_helper"
require_relative "../../../../test/support/active_titles"
require_relative "../../catalog/test/support/season_records"

class Game::OwnMetricsTest < ActiveSupport::TestCase
  include ActiveTitles
  include SeasonRecords

  NOW = Time.utc(2026, 12, 9, 12)
  THIS_WEEK = Date.new(2026, 12, 7)

  setup do
    travel_to NOW
    catalog_seasons(:one).update_columns(published_at: NOW - 10.days)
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

  test "a graded owner reads the focus service, the next grade's two conditions and the season figure" do
    wear_post(@member, service: "archives", grade: 3)
    claim_bonus_days(@member, 19, last: Game::DailyBonusClaim.day_of(Time.current) - 1)
    stand("archives" => [ 160, 80 ], "bourse" => [ 150, 40 ], "exploration" => [ 100, 60 ])
    [ 3, 2, 1 ].each { |back| snapshot(THIS_WEEK - 7 * back, "archives" => 70 + back, "bourse" => 30) }

    result = metrics

    assert_equal [ "archives", 3, false, 4 ], [ result.service, result.grade, result.seat_held, result.next_grade ]
    assert_equal [ Game::OwnMetrics::Conditions::Figure, Game::OwnMetrics::Conditions::Days ], result.conditions.map(&:class)
    figure, days = result.conditions
    assert_equal [ 160, 300, 400, nil, false, 240 ], [ figure.figure, figure.current_threshold, figure.next_threshold, figure.rise, figure.met?, figure.missing ]
    assert_equal [ 20, 30, 90, false, 70 ], [ days.days, days.current_floor, days.floor, days.met?, days.missing ]
    assert_equal 0, result.conditions_met
    assert_equal 0, result.season_figure
    assert_nil result.rank
  end

  test "the focus is the worn service, else the best position, the first service in order on a tie" do
    stand("bourse" => [ 5, 60 ], "exchanges" => [ 5, 60 ], "strategy" => [ 9, 30 ])

    assert_equal [ "bourse", 1, 2 ], metrics.then { [ it.service, it.grade, it.next_grade ] }

    wear_post(@member, service: "strategy", grade: 2)
    assert_equal [ "strategy", 2 ], metrics.then { [ it.service, it.grade ] }
  end

  def display(value) = Game::PlayerState.where(player_id: @member.id).update_all(title_display: value)

  test "the focus is the stored worn service when the member chose no title" do
    wear_post(@member, service: "archives", grade: 2)
    stand("archives" => [ 5, 20 ], "bourse" => [ 50, 90 ])
    display("none")

    assert_equal [ "archives", 2 ], metrics.then { [ it.service, it.grade ] }
  end

  test "the focus is the stored worn service when the member wears the staff title" do
    @member.update!(role: "moderator")
    wear_post(@member, service: "archives", grade: 2)
    stand("archives" => [ 5, 20 ], "bourse" => [ 50, 90 ])
    display("staff")

    assert_equal [ "archives", 2 ], metrics.then { [ it.service, it.grade ] }
  end

  test "the focus is the stored worn service when the daily bonus has lapsed, and the post reads as suspended" do
    Game::ServiceGrade.insert_all!([ { player_id: @member.id, service: "archives", grade: 3 } ])
    Game::PlayerState.upsert({ player_id: @member.id, worn_service: "archives" }, unique_by: :player_id)
    claim_bonus_days(@member, 1, last: Game::DailyBonusClaim.day_of(NOW) - 40)
    stand("archives" => [ 5, 20 ], "bourse" => [ 50, 90 ])

    result = metrics

    assert_equal [ "archives", 3, true ], [ result.service, result.grade, result.dormant ]
  end

  test "an active member is not dormant" do
    wear_post(@member, service: "archives", grade: 2)
    stand("archives" => [ 5, 20 ])

    assert_not metrics.dormant
  end

  test "a member with no grade has conditions for grade 2" do
    claim_bonus_days(@member, 14)
    stand("exploration" => [ 90, 70 ], "archives" => [ 4, 10 ])

    result = metrics

    assert_equal [ "exploration", 1, 2 ], [ result.service, result.grade, result.next_grade ]
    figure, days = result.conditions
    assert_nil figure.current_threshold
    assert_equal [ 90, 200, 14, nil, 14 ], [ figure.figure, figure.next_threshold, days.days, days.current_floor, days.floor ]
    assert days.met?
    assert_equal 1, result.conditions_met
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

  test "grade 5 has no next conditions" do
    wear_post(@member, service: "archives", grade: 5)
    stand("archives" => [ 900, 99 ], "bourse" => [ 50, 10 ])

    result = metrics

    assert result.highest?
    assert_nil result.next_grade
    assert_empty result.conditions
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


  def rival(name, sets: 0, at: NOW - 3.days, grade: 3)
    player = accounts_players(name)
    claim_bonus_days(player, 1, last: Game::DailyBonusClaim.day_of(NOW))
    Game::ServiceGrade.create!(player_id: player.id, service: "archives", grade:)
    count_sets(player, sets, at:)
    player
  end

  def count_sets(player, count, at: NOW - 3.days)
    first = Game::SetTier.count + 900_000
    Game::SetTier.insert_all!(Array.new(count) { { player_id: player.id, set_id: first + it, tier: "complete", reached_by: "trade", reached_at: at } })
  end


  def rank_of(sets:, grade: 3)
    wear_post(@member, service: "archives", grade:)
    count_sets(@member, sets)
    stand("archives" => [ sets, 50 ])
    metrics.rank
  end

  test "the rank is the member's position in the seat race, with the season figure beside it" do
    rival(:moderator, sets: 5)
    rival(:administrator, sets: 2)

    assert_equal 2, rank_of(sets: 3)
    assert_equal 3, metrics.season_figure
  end

  test "the rank follows the seating: a leader of a better-ranked race is seated there, so the next member leads here" do
    leader = rival(:moderator, sets: 5)
    rival(:administrator, sets: 2)
    Game::ServiceGrade.create!(player_id: leader.id, service: "exploration", grade: 3)
    Game::FirstDiscovery.where(card_season_id: catalog_card_seasons(:portal_one).id).update_all(player_id: leader.id, discovered_at: NOW - 3.days)
    Game::ServiceStanding.insert_all!([ { player_id: leader.id, service: "archives", figure: 5, percentile: 80 }, { player_id: leader.id, service: "exploration", figure: 1, percentile: 95 } ])

    assert_equal 1, rank_of(sets: 3)
  end

  test "below grade 3 the member has no rank and the seat race is not read" do
    rival(:moderator, sets: 5)

    assert_nil rank_of(sets: 3, grade: 2)
  end

  test "a member with no grade in the focus service has no rank" do
    stand("archives" => [ 3, 50 ])

    assert_nil metrics.rank
  end

  test "a member outside the race has no rank" do
    rival(:moderator, sets: 5)

    assert_nil rank_of(sets: 0)
  end

  test "an event before the latest publication counts for nothing" do
    leader = rival(:moderator, sets: 2)
    count_sets(leader, 9, at: NOW - 11.days)

    assert_equal 2, rank_of(sets: 1)
  end

  test "the rank is what the award seats at that same instant" do
    rival(:moderator, sets: 5)
    rival(:administrator, sets: 2)
    from = catalog_seasons(:one).published_at
    rank = rank_of(sets: 3)

    seat_season = published_season!(number: Catalog::SeasonFacts.call.published.maximum(:number) + 1, published_at: NOW)
    seats = Game::AwardSeats.new.call(season: seat_season).value!
    standings = Game::SeatRace.call(from:, to: NOW).fetch("archives")

    assert_equal standings.first.player_id, seats.fetch("archives")
    assert_equal standings.index { it.player_id == @member.id } + 1, rank
  end
end
