require "test_helper"

class ServiceStarsHelperTest < ActionView::TestCase
  include ProfileTitlesHelper

  def star(percentiles)
    rows = Game::Services::KEYS.zip(percentiles).map { |service, percentile| Game::ServiceStar::Row.new(service, nil, 0, percentile, nil) }
    Game::ServiceStar::Star.new(nil, nil, nil, false, rows)
  end

  test "a branch at 0 % sits on the centre, at 100 % on the outer ring, archives at the top then clockwise" do
    assert_equal [ 150.0, 150.0 ], radar_point(3, 0)
    assert_equal [ 150.0, 46.0 ], radar_point(0, 100)
    assert_equal [ 248.9, 117.9 ], radar_point(1, 100)
    assert_equal [ 211.1, 234.1 ], radar_point(2, 100)
    assert_equal [ 88.9, 234.1 ], radar_point(3, 100)
    assert_equal [ 51.1, 117.9 ], radar_point(4, 100)
    assert_equal "150.0,124.0 174.7,142.0 165.3,171.0 134.7,171.0 125.3,142.0", radar_rings.first
  end

  test "the labels sit past the outer ring, anchored away from the centre" do
    assert_equal ServiceStarsHelper::RadarLabel.new(150.0, 28.0, "middle"), radar_label(0)
    assert_equal ServiceStarsHelper::RadarLabel.new(269.8, 115.1, "start"), radar_label(1)
    assert_equal ServiceStarsHelper::RadarLabel.new(75.9, 261.9, "end"), radar_label(3)
  end

  test "the radar's sentence reads each service's top share" do
    I18n.with_locale(:en) do
      assert_equal "Archives: top 28%, Exchange: top 60%, Trades: top 45%, Exploration: top 9%, Strategy: top 100%",
        service_star_sentence(star([ 72, 40, 55, 91, 0 ]))
    end
    I18n.with_locale(:fr) do
      assert_match(/\AArchives : top 28 %, Bourse : top 60 %/, service_star_sentence(star([ 72, 40, 55, 91, 0 ])))
    end
  end
end
