require "test_helper"

class ArenaHelperTest < ActionView::TestCase
  test "the pile shows a single card back only for the last card, then thins as the deck runs out, up to four" do
    { 0 => 0, 1 => 1, 2 => 2, 4 => 2, 5 => 3, 8 => 3, 9 => 4, 15 => 4, 40 => 4 }.each do |cards, layers|
      assert_equal layers, arena_pile_layers(cards), "#{cards} cards"
    end
  end

  test "a card title with a long word gets a smaller font, so the word is not cut" do
    { "Squad" => "", "Nightmare Reaper" => "arena-card__name--long", "ULTRAKILL" => "arena-card__name--long", "Pathfinder: Wrath" => "arena-card__name--longer",
      "Counter-Strike 2" => "arena-card__name--longer" }.each do |title, fit|
      assert_equal fit, arena_title_fit(title).to_s, title
    end
  end

  test "every summoned unit has a cover of its own, drawn like a game's" do
    covers = Game::DuelRules.arena::Tokens.keys.map { ApplicationController.helpers.arena_cover(Game::ArenaSeatView.token_face(it)) }

    assert_equal covers.uniq, covers
    assert(covers.all? { it.end_with?(".webp") })
  end

  test "places the cart by hundredths of the goal, on the side of the player ahead" do
    {
      0 => "arena-track arena-track--tens-0 arena-track--units-0",
      37 => "arena-track arena-track--tens-3 arena-track--units-7 arena-track--ahead",
      -8 => "arena-track arena-track--tens-0 arena-track--units-8 arena-track--behind",
      -130 => "arena-track arena-track--tens-10 arena-track--units-0 arena-track--behind"
    }.each { |lead, classes| assert_equal classes, arena_track_classes(lead, 100) }
  end
end
