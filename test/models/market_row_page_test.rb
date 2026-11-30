require "test_helper"

class MarketRowPageTest < ActiveSupport::TestCase
  def sections(groups, page, limit: 3)
    total = groups.values.sum(&:size)
    offset = (page - 1) * limit
    MarketRowPage.sections(groups, offset:, limit: (total - offset).clamp(0, limit))
      .map { [ it.group, it.rows, it.following, it.empty ] }
  end

  test "every group comes on every page, holding only the rows the page reaches, so later pages append to lists already on screen" do
    groups = { "in-progress" => %w[a b c d], "recent" => %w[e f] }

    assert_equal [ [ "in-progress", %w[a b c], "d", false ], [ "recent", [], "e", false ] ], sections(groups, 1)
    assert_equal [ [ "in-progress", %w[d], nil, false ], [ "recent", %w[e f], nil, false ] ], sections(groups, 2)
  end

  test "a group with no row says so on every page" do
    assert_equal [ [ "in-progress", [], nil, true ], [ "ended", %w[a b], nil, false ] ], sections({ "in-progress" => [], "ended" => %w[a b] }, 1)
    assert_equal [ [ "in-progress", %w[d e f], nil, false ], [ "ended", [], nil, true ] ], sections({ "in-progress" => %w[a b c d e f], "ended" => [] }, 2)
  end

  test "a page past the end holds no row" do
    assert_equal [ [ "in-progress", [], "a", false ] ], MarketRowPage.sections({ "in-progress" => %w[a] }, offset: 0, limit: 0).map { [ it.group, it.rows, it.following, it.empty ] }
  end
end
