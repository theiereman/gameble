require "test_helper"

class MarketRowPageTest < ActiveSupport::TestCase
  def sections(groups, page, limit: 3, keep_empty: false)
    total = groups.values.sum(&:size)
    offset = (page - 1) * limit
    MarketRowPage.sections(groups, offset:, limit:, last_page: offset + limit >= total, keep_empty:)
      .map { [ it.group, it.rows, it.opens, it.following ] }
  end

  test "a page ending inside the first group leaves the second for the next page, which finishes the first then opens the second" do
    groups = { "in-progress" => %w[a b c d], "recent" => %w[e f] }

    assert_equal [ [ "in-progress", %w[a b c], true, "d" ] ], sections(groups, 1)
    assert_equal [ [ "in-progress", %w[d], false, nil ], [ "recent", %w[e f], true, nil ] ], sections(groups, 2)
  end

  test "a group that starts right after a full page opens on the next one" do
    groups = { "in-progress" => %w[a b c], "recent" => %w[d] }

    assert_equal [ [ "in-progress", %w[a b c], true, nil ] ], sections(groups, 1)
    assert_equal [ [ "recent", %w[d], true, nil ] ], sections(groups, 2)
  end

  test "an empty group kept on screen falls where its first row would, or on the last page" do
    assert_equal [ [ "in-progress", [], true, nil ], [ "ended", %w[a b], true, nil ] ],
      sections({ "in-progress" => [], "ended" => %w[a b] }, 1, keep_empty: true)
    assert_equal [ [ "in-progress", %w[d e f], false, nil ], [ "ended", [], true, nil ] ],
      sections({ "in-progress" => %w[a b c d e f], "ended" => [] }, 2, keep_empty: true)
    assert_equal [ [ "in-progress", %w[a b c], true, "d" ] ], sections({ "in-progress" => %w[a b c d e f], "ended" => [] }, 1, keep_empty: true)
    assert_equal [ [ "in-progress", [], true, nil ], [ "ended", [], true, nil ] ], sections({ "in-progress" => [], "ended" => [] }, 1, keep_empty: true)
  end

  test "an empty group is left out unless kept" do
    assert_equal [ [ "recent", %w[a], true, nil ] ], sections({ "in-progress" => [], "recent" => %w[a] }, 1)
  end
end
