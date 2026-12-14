require "test_helper"

class Game::ServicesTest < ActiveSupport::TestCase
  def measure(days_of_service, feats: [], **figures)
    Game::ServiceMeasures::Measure.new(player_id: 1, figures: Game::Services::KEYS.index_with { figures.fetch(it.to_sym, 0) }, days_of_service:, feats:)
  end

  def thresholds(**by_service)
    Game::Services::KEYS.index_with { by_service.fetch(it.to_sym, { 2 => 1, 3 => 1, 4 => 1, 5 => 1 }) }
  end

  test "the thresholds are the discrete percentiles of the figures" do
    figures = (1..100).to_a.shuffle

    assert_equal({ 2 => 50, 3 => 75, 4 => 90, 5 => 97 }, Game::Services.thresholds("archives" => figures).fetch("archives"))
    assert_equal({ 2 => 2, 3 => 3, 4 => 4, 5 => 4 }, Game::Services.thresholds("archives" => [ 4, 1, 3, 2 ]).fetch("archives"))
  end

  test "a service nobody practises, or no member at all, puts every threshold at 1" do
    assert_equal({ 2 => 1, 3 => 1, 4 => 1, 5 => 1 }, Game::Services.thresholds("strategy" => [ 0, 0, 0 ]).fetch("strategy"))
    assert_equal({ 2 => 1, 3 => 1, 4 => 1, 5 => 1 }, Game::Services.thresholds("strategy" => []).fetch("strategy"))
  end

  test "a percentile counts the members strictly below, so ties share one and a lone member stands at 0" do
    assert_equal [ 0, 0, 50, 75 ], Game::Services.percentiles([ 0, 0, 3, 7 ])
    assert_equal [ 75, 0, 50, 0 ], Game::Services.percentiles([ 7, 0, 3, 0 ])
    assert_equal [ 0, 0, 0 ], Game::Services.percentiles([ 5, 5, 5 ])
    assert_equal [ 0 ], Game::Services.percentiles([ 12 ])
    assert_equal [], Game::Services.percentiles([])
    assert_equal 99, Game::Services.percentiles((1..100).to_a).max
  end

  test "a grade needs both the figure and the days of service" do
    archives = { 2 => 10, 3 => 20, 4 => 30, 5 => 40 }

    assert_equal({ "archives" => 2 }, Game::Services.earned_grades(measure(14, archives: 10), thresholds(archives:)))
    assert_equal({ "archives" => 2 }, Game::Services.earned_grades(measure(20, archives: 30), thresholds(archives:)))
    assert_equal({ "archives" => 3 }, Game::Services.earned_grades(measure(30, archives: 30), thresholds(archives:)))
    assert_equal({}, Game::Services.earned_grades(measure(13, archives: 40), thresholds(archives:)))
    assert_equal({}, Game::Services.earned_grades(measure(200, archives: 9), thresholds(archives:)))
  end

  test "a zero figure earns nothing, and grade 5 needs the service's top feat besides the figure and the days" do
    archives = { 2 => 10, 3 => 20, 4 => 30, 5 => 40 }

    assert_equal({ "exchanges" => 4 }, Game::Services.earned_grades(measure(400, exchanges: 5), thresholds))
    assert_equal({ "exchanges" => 5 }, Game::Services.earned_grades(measure(400, exchanges: 5, feats: [ "exchanges" ]), thresholds))
    assert_equal({ "archives" => 4 }, Game::Services.earned_grades(measure(400, archives: 40, feats: [ "exchanges" ]), thresholds(archives:)))
    assert_equal({ "archives" => 4 }, Game::Services.earned_grades(measure(400, archives: 30, feats: [ "archives" ]), thresholds(archives:)))
    assert_equal({ "archives" => 4 }, Game::Services.earned_grades(measure(179, archives: 40, feats: [ "archives" ]), thresholds(archives:)))
  end

  test "strategy reaches 5 only with its top feat, a duel achievement" do
    assert_includes Game::Achievements.offered_keys, Game::Services::FEATS.fetch("strategy")
    assert_equal({ "strategy" => 4 }, Game::Services.earned_grades(measure(400, strategy: 100), thresholds))
    assert_equal({ "strategy" => 5 }, Game::Services.earned_grades(measure(400, strategy: 100, feats: [ "strategy" ]), thresholds))
  end

  test "each service's top feat is an achievement of the catalogue" do
    assert_equal Game::Services::KEYS, Game::Services::FEATS.keys
    assert Game::Services::FEATS.values.all? { Game::Achievements.find(it) }
  end

  test "the worn service changes only for a strictly higher grade; among equals, the service where the member ranks highest" do
    assert_equal "archives", Game::Services.worn({ "exchanges" => 2, "archives" => 2 }, nil)
    assert_equal "exchanges", Game::Services.worn({ "exchanges" => 2, "archives" => 2 }, nil, { "archives" => 60, "exchanges" => 92 })
    assert_equal "archives", Game::Services.worn({ "exchanges" => 2, "archives" => 2 }, nil, { "archives" => 80, "exchanges" => 80 })
    assert_equal "archives", Game::Services.worn({ "exchanges" => 2, "archives" => 2 }, "archives", { "archives" => 60, "exchanges" => 92 })
    assert_equal "exchanges", Game::Services.worn({ "archives" => 3, "exchanges" => 3 }, "exchanges")
    assert_equal "exchanges", Game::Services.worn({ "archives" => 3, "exchanges" => 4 }, "archives")
    assert_nil Game::Services.worn({}, nil)
  end

  test "a member's percentile in each service, from the cohort's figures" do
    measure = ->(player_id, archives) { Game::ServiceMeasures::Measure.new(player_id:, figures: Game::Services::KEYS.to_h { [ it, 0 ] }.merge("archives" => archives), days_of_service: 0, feats: []) }

    standings = Game::Services.standings([ measure.(1, 5), measure.(2, 50) ])

    assert_equal 0, standings[1]["archives"]
    assert_equal 50, standings[2]["archives"]
    assert_equal 0, standings[2]["bourse"]
  end
end
