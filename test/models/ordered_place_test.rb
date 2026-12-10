require "test_helper"

class OrderedPlaceTest < ActiveSupport::TestCase
  test "a row's place follows the relation's own order, with its neighbours and the total" do
    relation = Catalog::CardFacts.call.order(slug: :desc, id: :asc)
    ids = relation.pluck(:id)
    assert_operator ids.size, :>=, 3

    middle = OrderedPlace.of(relation, ids[1])
    assert_equal OrderedPlace::Place.new(position: 2, total: ids.size, previous: ids[0], next: ids[2]), middle

    first = OrderedPlace.of(relation, ids.first)
    assert_equal [ 1, nil, ids[1] ], [ first.position, first.previous, first.next ]
    assert_nil OrderedPlace.of(relation, ids.last).next
  end

  test "a row outside the relation has no place" do
    relation = Catalog::CardFacts.call.order(:id)

    assert_nil OrderedPlace.of(relation.where.not(id: relation.first.id), relation.first.id)
  end
end
