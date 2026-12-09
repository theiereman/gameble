require "test_helper"

class DeckStatsTest < ActiveSupport::TestCase
  Card = Data.define(:attack, :defence)
  Reference = Data.define(:attack, :defence)

  test "the deck editor's figures against the average card, the dodge on every card, an empty place left out" do
    places = [ Card.new(8, 2), Card.new(2, 4), nil, Card.new(4, 4) ]

    stats = DeckStats.of(places, Reference.new(attack: 4, defence: 2))

    assert_in_delta (0.8 + 0.5 + 4.0 / 6) / 3, stats.hit
    assert_in_delta (0.8 * 6 + 0.5 * 0 + 4.0 / 6 * 2) / 3, stats.damage
    assert_in_delta (2.0 / 6 + 0.5 + 4.0 / 8) / 3, stats.dodge
    assert_in_delta 10 / 3.0, stats.defence
  end

  test "an empty deck reads zero everywhere" do
    stats = DeckStats.of([ nil ] * 8, Reference.new(attack: 4, defence: 2))

    assert_equal [ 0.0, 0.0, 0.0, 0.0 ], stats.to_h.values
  end
end
