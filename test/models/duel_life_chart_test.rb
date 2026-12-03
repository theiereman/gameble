require "test_helper"

# The life chart of a finished duel: each side's line starts at its full life and steps at the shot that cost it life,
# a life below zero sits on the zero line, and the grid marks every ten points of the larger life.
class DuelLifeChartTest < ActiveSupport::TestCase
  def chart
    shot = Data.define(:mine_life, :theirs_life)
    DuelLifeChart.new([ shot.new(mine_life: 22, theirs_life: 10), shot.new(mine_life: -3, theirs_life: 10) ], mine: 22, theirs: 21)
  end

  test "each side's line steps down at the start of the shot that cost it life and ends on the zero line" do
    assert_equal "M0,14.0 V14.0 H100 V170.0 H200", chart.path(:mine)
    assert_equal "M0,21.1 V99.1 H100 V99.1 H200", chart.path(:theirs)
    assert_equal "M0,21.1 H72", chart.start_path(:theirs)
  end

  test "the grid marks every ten points up to the larger life, and the columns are a hundred wide" do
    assert_equal [ [ 0, 170.0 ], [ 10, 99.1 ], [ 20, 28.2 ] ], chart.levels.map { [ it.life, it.y ] }
    assert_equal "0 0 200 184", chart.view_box
    assert_equal [ 100 ], chart.column_edges
    assert_equal 102, chart.band_x(1)
  end
end
