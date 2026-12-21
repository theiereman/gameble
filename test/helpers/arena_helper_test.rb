require "test_helper"

class ArenaHelperTest < ActionView::TestCase
  test "the pile shows a single card back only for the last card, then thins as the deck runs out, up to four" do
    { 0 => 0, 1 => 1, 2 => 2, 4 => 2, 5 => 3, 8 => 3, 9 => 4, 15 => 4, 40 => 4 }.each do |cards, layers|
      assert_equal layers, arena_pile_layers(cards), "#{cards} cards"
    end
  end
end
