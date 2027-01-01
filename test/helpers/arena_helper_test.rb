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
      [ 0, 100 ] => "tens-0 units-0",
      [ 37, 100 ] => "tens-3 units-7 ahead",
      [ -8, 100 ] => "tens-0 units-8 behind",
      [ -130, 100 ] => "tens-10 units-0 full behind",
      [ 37, 70 ] => "tens-3 units-7 goal-7 ahead",
      [ 75, 70 ] => "tens-7 units-0 goal-7 full ahead"
    }.each do |(lead, goal), steps|
      assert_equal [ "arena-track", *steps.split.map { "arena-track--#{it}" } ].join(" "), arena_track_classes(lead, goal)
    end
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
