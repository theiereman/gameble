require "test_helper"

class Catalog::DuelDecilesTest < ActiveSupport::TestCase
  Row = Struct.new(:id, :review_count, :rating)

  def values(counts, ratings = counts)
    rows = counts.each_with_index.map { |count, index| Row.new(index, count, ratings[index]) }
    Catalog::DuelDeciles.call(rows)
  end

  test "ten distinct cards take attack 1 to 10 and defence halved up" do
    result = values((1..10).to_a)

    assert_equal (1..10).to_a, result.values.map(&:first)
    assert_equal [ 1, 1, 2, 2, 3, 3, 4, 4, 5, 5 ], result.values.map(&:last)
  end

  test "tied values share the decile of their middle rank" do
    result = values([ 5, 5, 5, 9 ])

    assert_equal [ 3, 3, 3, 8 ], result.values.map(&:first)
  end

  test "a lone card is decile 1" do
    assert_equal({ 0 => [ 1, 1 ] }, values([ 3 ]))
  end

  test "a card without review count has no values and does not count" do
    result = values([ nil, 4, 8 ], [ 50, 50, 90 ])

    assert_equal({ 1 => [ 1, 1 ], 2 => [ 6, 3 ] }, result)
    assert_not result.key?(0)
  end
end
