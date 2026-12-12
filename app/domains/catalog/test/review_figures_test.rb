require "test_helper"

class Catalog::ReviewFiguresTest < ActiveSupport::TestCase
  test "gives the review figures of the card seasons that have a count" do
    counted = catalog_card_seasons(:portal_one)
    uncounted = catalog_card_seasons(:rare_card_one)
    counted.update_columns(review_count: 40, rating: 88)
    uncounted.update_columns(review_count: nil)

    figures = Catalog::ReviewFigures.call([ counted.id, uncounted.id ])

    assert_equal [ counted.id ], figures.keys
    assert_equal [ 40, 88 ], [ figures[counted.id].count, figures[counted.id].positive_percent.to_i ]
    assert_empty Catalog::ReviewFigures.call([])
  end
end
