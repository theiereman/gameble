require "test_helper"

class ArenaHelperTest < ActionView::TestCase
  test "the pile shows one more card back for every four cards left, up to four" do
    { 0 => 0, 1 => 1, 4 => 1, 5 => 2, 9 => 3, 12 => 3, 13 => 4, 15 => 4, 40 => 4 }.each do |cards, layers|
      assert_equal layers, arena_pile_layers(cards), "#{cards} cards"
    end
  end
end
