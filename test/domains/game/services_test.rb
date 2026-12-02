require "test_helper"

class Game::ServicesTest < ActiveSupport::TestCase
  def measure(days_of_service, **figures)
    Game::ServiceMeasures::Measure.new(player_id: 1, figures: Game::Services::KEYS.index_with { figures.fetch(it.to_sym, 0) }, days_of_service:)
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

  test "a grade needs both the figure and the days of service" do
    archives = { 2 => 10, 3 => 20, 4 => 30, 5 => 40 }

    assert_equal({ "archives" => 2 }, Game::Services.earned_grades(measure(14, archives: 10), thresholds(archives:)))
    assert_equal({ "archives" => 2 }, Game::Services.earned_grades(measure(20, archives: 30), thresholds(archives:)))
    assert_equal({ "archives" => 3 }, Game::Services.earned_grades(measure(30, archives: 30), thresholds(archives:)))
    assert_equal({}, Game::Services.earned_grades(measure(13, archives: 40), thresholds(archives:)))
    assert_equal({}, Game::Services.earned_grades(measure(200, archives: 9), thresholds(archives:)))
  end

  test "a zero figure earns nothing, and no grade above 4 is earned" do
    assert_equal({ "exchanges" => 4 }, Game::Services.earned_grades(measure(400, exchanges: 5), thresholds))
  end

  test "the worn service changes only for a strictly higher grade, the first service in order among equals" do
    assert_equal "archives", Game::Services.worn({ "exchanges" => 2, "archives" => 2 }, nil)
    assert_equal "exchanges", Game::Services.worn({ "archives" => 3, "exchanges" => 3 }, "exchanges")
    assert_equal "exchanges", Game::Services.worn({ "archives" => 3, "exchanges" => 4 }, "archives")
    assert_nil Game::Services.worn({}, nil)
  end
end
