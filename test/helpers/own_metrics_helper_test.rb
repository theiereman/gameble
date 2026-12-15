require "test_helper"
require_relative "../../app/domains/accounts/test/support/player_records"

class OwnMetricsHelperTest < ActionView::TestCase
  include PlayerRecords
  include ProfileTitlesHelper
  include ServiceStarsHelper

  Post = Game::OwnMetrics::Post
  Figure = Game::OwnMetrics::Conditions::Figure
  Days = Game::OwnMetrics::Conditions::Days
  Feat = Game::OwnMetrics::Conditions::Feat

  def post(service: "exploration", grade: 3, seat_held: false, race: nil) = Post.new(service, grade, seat_held, 0, race)

  test "the gauge fills in proportion to its target and never past it" do
    assert_equal 47.0, metrics_fill(47, 100)
    assert_equal 100, metrics_fill(250, 100)
    assert_equal 100, metrics_fill(0, 0)
    assert_equal 0.0, metrics_fill(0, 90)
  end

  test "the gauge's spoken text gives the value and the target" do
    assert_equal "1,200 of 3,000 required", I18n.with_locale(:en) { metrics_gauge_text(1200, 3000) }
  end

  test "the career track is five grades then the seat, with the current one and the seat's state" do
    steps = metrics_steps(post(seat_held: true))

    assert_equal %i[reached reached current upcoming upcoming seat_held], steps.map(&:state)
    assert_equal %w[1 2 3 4 5 Siège], I18n.with_locale(:fr) { metrics_steps(post(seat_held: true)).map(&:label) }
  end

  test "the seat step is still to win when the seat is not held" do
    assert_equal %i[current upcoming upcoming upcoming upcoming seat], metrics_steps(post(grade: 1)).map(&:state)
  end

  test "a player with no post has an empty track" do
    assert_equal %i[upcoming upcoming upcoming upcoming upcoming seat], metrics_steps(Post.none).map(&:state)
  end

  test "the current post is the seat when held, else the grade's post, else none" do
    I18n.with_locale(:en) do
      assert_equal "No post", metrics_post(post(service: "bourse", grade: 1))
      assert_equal "No post", metrics_post(Post.none)
      assert_equal "Junior Accountant", metrics_post(post(service: "bourse", grade: 2))
      assert_equal "Director of the Exchange", metrics_post(post(service: "bourse", grade: 2, seat_held: true))
    end
  end

  test "the rank reads as an ordinal, and an em dash outside the race" do
    race = Struct.new(:rank)

    I18n.with_locale(:fr) do
      assert_equal "2e", metrics_rank(race.new(2))
      assert_equal "1er", metrics_rank(race.new(1))
      assert_equal "—", metrics_rank(race.new(nil))
    end
  end

  test "each condition has a name and a status in its own unit" do
    I18n.with_locale(:fr) do
      assert_equal "Sets complétés", metrics_condition_name(Figure.new("archives", 47, 300, 400, nil))
      assert_equal "Jours de service", metrics_condition_name(Days.new(47, 30, 90))
      assert_equal "Objectifs de prospection dépassés", metrics_condition_name(Feat.new("prospecting_targets_exceeded", nil))
      assert_equal "Encore 43 jours", metrics_status(Days.new(47, 30, 90))
      assert_equal "Encore 1 set", metrics_status(Figure.new("archives", 399, 300, 400, nil))
      assert_equal "Encore 239 PiCoins", metrics_status(Figure.new("bourse", 1, 300, 240, nil))
      assert_equal "Pas encore obtenu", metrics_status(Feat.new("prospecting_targets_exceeded", nil))
      assert_equal "Remplie", metrics_status(Days.new(90, 30, 90))
    end
  end
end
