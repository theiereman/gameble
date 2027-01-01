require "test_helper"

class ArenaHelperTest < ActionView::TestCase
  Progress = Struct.new(:family, :count, :tier, :tiers)
  Weighed = Struct.new(:family, :rarity)

  test "every summoned unit has a drawing of its own among the pixel art" do
    Game::SeasonDuels.tokens.each do |token|
      drawing = "duel-token-#{token.to_s.dasherize}"

      assert_includes ApplicationController.helpers.arena_art(SeasonTutorial.face(token), :slot), drawing
      assert_path_exists Rails.root.join("app/frontend/images/pixel/#{drawing}.svg")
    end
  end

  test "fills the bar by hundredths of the goal, on the side of the player ahead" do
    {
      0 => "arena-track arena-track--tens-0 arena-track--units-0",
      37 => "arena-track arena-track--tens-3 arena-track--units-7 arena-track--ahead",
      -8 => "arena-track arena-track--tens-0 arena-track--units-8 arena-track--behind",
      -130 => "arena-track arena-track--tens-10 arena-track--units-0 arena-track--behind"
    }.each { |lead, classes| assert_equal classes, arena_track_classes(lead, 100) }
  end

  test "a family counts up to its first tier, then shows the level it reached" do
    I18n.with_locale(:en) do
      { [ 0, 0 ] => "0/3", [ 2, 0 ] => "2/3", [ 3, 1 ] => "Lvl 1", [ 4, 2 ] => "Lvl 2", [ 6, 3 ] => "Lvl 3" }.each do |(count, tier), shown|
        assert_equal shown, arena_family_progress(Progress.new(:fps, count, tier, [ 3, 4, 5 ]))
      end
    end
  end

  test "only a legendary carries a weight in its family" do
    assert_equal 2, arena_family_weight(Weighed.new(:fps, :legendary))
    %i[common uncommon rare epic token].each { assert_nil arena_family_weight(Weighed.new(:fps, it)) }
  end
end
