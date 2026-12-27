require "test_helper"

class ArenaHelperTest < ActionView::TestCase
  test "every summoned unit has a cover of its own, drawn like a game's" do
    covers = Game::SeasonDuels.tokens.map { ApplicationController.helpers.arena_cover(SeasonTutorial.face(it)) }

    assert_equal covers.uniq, covers
    assert(covers.all? { it.end_with?(".webp") })
  end

  test "fills the bar by hundredths of the goal, on the side of the player ahead" do
    {
      0 => "arena-track arena-track--tens-0 arena-track--units-0",
      37 => "arena-track arena-track--tens-3 arena-track--units-7 arena-track--ahead",
      -8 => "arena-track arena-track--tens-0 arena-track--units-8 arena-track--behind",
      -130 => "arena-track arena-track--tens-10 arena-track--units-0 arena-track--behind"
    }.each { |lead, classes| assert_equal classes, arena_track_classes(lead, 100) }
  end
end
