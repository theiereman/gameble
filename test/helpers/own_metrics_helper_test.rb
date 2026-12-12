require "test_helper"
require_relative "../../app/domains/accounts/test/support/player_records"

class OwnMetricsHelperTest < ActionView::TestCase
  include PlayerRecords
  include ProfileTitlesHelper
  include ServiceStarsHelper

  Chart = Game::OwnMetrics::Evolution::Chart
  Mark = Game::OwnMetrics::Evolution::Mark
  WEEKS = [ Date.new(2026, 11, 16), Date.new(2026, 11, 23), Date.new(2026, 11, 30) ].freeze

  def series(archives:) = Game::Services::KEYS.index_with { |service| service == "archives" ? archives : [ nil, nil, nil ] }

  test "the gauge scales to the larger of the value and the next threshold plus a margin, so the next tick is never at the edge" do
    gauge = metrics_gauge(100, 50, 200, nil)

    assert_equal [ 130.4, 65.2, 260.9 ], [ gauge.fill, gauge.current.x, gauge.target.x ]
    assert_operator gauge.target.x, :<, OwnMetricsHelper::GAUGE_WIDTH
    assert_nil gauge.rise_from
  end

  test "a value past the next threshold stretches the scale, the tick stays inside" do
    gauge = metrics_gauge(400, nil, 200, nil)

    assert_nil gauge.current
    assert_in_delta 150.0 / 1.15, gauge.target.x, 0.1
    assert_operator gauge.fill, :<, OwnMetricsHelper::GAUGE_WIDTH
  end

  test "the rise zone spans from the next threshold minus the rise to the next threshold" do
    gauge = metrics_gauge(100, 50, 200, 40)

    assert_equal [ 208.7, 52.2 ], [ gauge.rise_from, gauge.rise_width ]
    assert_in_delta gauge.target.x, gauge.rise_from + gauge.rise_width, 0.1
  end

  test "no rise or a fall draws no zone and prints no text" do
    assert_nil metrics_gauge(100, 50, 200, 0).rise_from
    assert_nil metrics_gauge(100, 50, 200, -5).rise_from
    assert_nil metrics_rise(nil)
    assert_nil metrics_rise(-5)
    assert_equal '<span aria-hidden="true">▲</span> 40 in 4 weeks', I18n.with_locale(:en) { metrics_rise(40) }
  end

  test "tick labels run toward the middle so they stay inside the gauge" do
    gauge = metrics_gauge(100, 10, 200, nil)

    assert_equal "start", gauge.current.anchor
    assert_equal "end", gauge.target.anchor
    assert_operator gauge.current.label_x, :>, gauge.current.x
    assert_operator gauge.target.label_x, :<, gauge.target.x
  end

  test "the career track is five grades then the seat, with the current one and the seat's state" do
    metrics = Game::OwnMetrics::Metrics.new(service: "exploration", grade: 3, seat_held: true, next_grade: 4, conditions: [], mutation: nil, race: nil, evolution: nil, dormant: false)

    steps = metrics_steps(metrics)

    assert_equal %i[reached reached current upcoming upcoming seat_held], steps.map(&:state)
    assert_equal %w[1 2 3 4 5 Siège], I18n.with_locale(:fr) { metrics_steps(metrics).map(&:label) }
  end

  test "the seat step is still to win when the seat is not held" do
    metrics = Game::OwnMetrics::Metrics.new(service: "exploration", grade: 1, seat_held: false, next_grade: 2, conditions: [], mutation: nil, race: nil, evolution: nil, dormant: false)

    assert_equal %i[current upcoming upcoming upcoming upcoming seat], metrics_steps(metrics).map(&:state)
  end

  test "the current post is the seat when held, else the grade's post, else none" do
    base = { service: "bourse", seat_held: false, next_grade: 2, conditions: [], mutation: nil, race: nil, evolution: nil, dormant: false }

    I18n.with_locale(:en) do
      assert_equal "No post", metrics_post(Game::OwnMetrics::Metrics.new(grade: 1, **base))
      assert_equal "Junior Accountant", metrics_post(Game::OwnMetrics::Metrics.new(grade: 2, **base))
      assert_equal "Director of the Exchange", metrics_post(Game::OwnMetrics::Metrics.new(grade: 2, **base, seat_held: true))
    end
  end

  test "each service's line breaks where the member had no row, a lone week is a dot, the focus line comes last" do
    chart = Chart.new(WEEKS, series(archives: [ 50, nil, 60 ]).merge("bourse" => [ 10, 20, 30 ]), [])

    lines = evolution_lines(chart, "bourse")

    assert_equal %w[archives exchanges exploration strategy bourse], lines.map(&:service)
    archives = lines.first
    assert_empty archives.runs
    assert_equal [ [ 12.0, 59.5 ], [ 348.0, 49.8 ] ], archives.dots
    bourse = lines.last
    assert bourse.focus
    assert_equal 1, bourse.runs.size
    assert_equal 3, bourse.runs.first.split.size
  end

  test "the best position is at the top of the chart and week one at the left edge" do
    chart = Chart.new(WEEKS, series(archives: [ 99, 0, nil ]), [])

    points = evolution_lines(chart, "archives").last.runs.first.split.map { it.split(",").map(&:to_f) }

    assert_equal [ [ 12.0, 12.0 ], [ 180.0, 108.0 ] ], points
  end

  test "a single week sits in the middle" do
    chart = Chart.new([ WEEKS.first ], Game::Services::KEYS.index_with { [ 50 ] }, [])

    assert_equal [ [ 180.0, 59.5 ] ], evolution_lines(chart, "archives").first.dots
  end

  test "a mark sits on its service's position that week, or at the top when the member has no row" do
    chart = Chart.new(WEEKS, series(archives: [ 50, nil, 60 ]), [])

    on_line = evolution_mark(Mark.new(:promotion, WEEKS.first, "archives", 3), chart)
    off_line = evolution_mark(Mark.new(:feat, WEEKS[1], "archives", nil), chart)

    assert_match(/\A12\.0,54\.5 /, on_line.points)
    assert_match(/\A180\.0,7\.0 /, off_line.points)
    assert_equal 4, off_line.points.split.size
    assert_equal 3, on_line.points.split.size
  end

  test "a mark's text names its week and what happened" do
    I18n.with_locale(:fr) do
      assert_equal "Semaine du 16 novembre 2026 : promotion, Archiviste senior", evolution_mark_text(Mark.new(:promotion, WEEKS.first, "archives", 4))
      assert_equal "Semaine du 1er décembre 2026 : haut fait obtenu, Actionnaire de référence",
        evolution_mark_text(Mark.new(:feat, Date.new(2026, 12, 1), "archives", nil))
    end
  end

  test "the chart's sentence gives the first and last share of each service that has points" do
    chart = Chart.new(WEEKS, series(archives: [ 50, nil, 60 ]), [])

    assert_equal "Evolution of your position by service: Archives: top 50% then top 40%.", I18n.with_locale(:en) { evolution_sentence(chart) }
  end

  def racer(rank, figure, name: "Ada", me: false, shown: true) = Game::OwnMetrics::Race::Entry.new(rank, unsaved_player(persona_name: name), figure, me, shown)

  def race(entries, state: :running, ahead: nil, behind: nil) = Game::OwnMetrics::Race.new("archives", 2, state, entries, ahead, behind)

  test "a racer is named by their persona, nameless without one, and You for the owner" do
    I18n.with_locale(:en) do
      assert_equal "Ada", race_name(racer(1, 5))
      assert_equal "Nameless player", race_name(racer(1, 5, name: " "))
      assert_equal "You", race_name(racer(1, 5, me: true))
    end
  end

  test "a racer whose profile the owner cannot see is nameless, and the gap lines still say how far" do
    entries = [ racer(1, 412, name: "Ada", shown: false), racer(2, 328, me: true) ]

    I18n.with_locale(:en) do
      assert_equal "Nameless player", race_name(entries.first)
      assert_equal [ "Nameless player is 84 sets completed ahead of you." ], race_gap_lines(race(entries, ahead: 84))
    end
  end

  test "a racer's bar is their figure over the number one's, the number one's full" do
    entries = [ racer(1, 412), racer(2, 206, me: true) ]
    race = race(entries)

    assert_equal [ 100.0, 50.0 ], entries.map { race_bar_width(race, it) }
  end

  test "the gap lines name the number one ahead and the member behind, with the service's unit" do
    entries = [ racer(1, 412, name: "Ada"), racer(2, 328, me: true), racer(3, 316, name: "Bo") ]

    I18n.with_locale(:en) do
      assert_equal [ "Ada is 84 sets completed ahead of you.", "Bo is 12 sets completed behind you." ], race_gap_lines(race(entries, ahead: 84, behind: 12))
    end
  end

  test "a gap of zero reads as a tie, and a lone member as alone" do
    entries = [ racer(1, 3, name: "Ada"), racer(2, 3, me: true) ]

    I18n.with_locale(:en) do
      assert_equal [ "Level with Ada, who is ahead on the older last count." ], race_gap_lines(race(entries, ahead: 0))
      assert_equal [ "Level with Bo, but you are ahead on the older last count." ], race_gap_lines(race([ racer(1, 3, me: true), racer(2, 3, name: "Bo") ], behind: 0))
      assert_equal [ "You are alone in the race." ], race_gap_lines(race([ racer(1, 3, me: true) ]))
    end
  end

  test "only a running race has gap lines" do
    assert_empty race_gap_lines(race([ racer(1, 3) ], state: :outside))
    assert_empty race_gap_lines(race([ racer(1, 3) ], state: :dormant))
    assert_empty race_gap_lines(race([], state: :vacant))
  end
end
