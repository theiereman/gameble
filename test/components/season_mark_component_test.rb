require "test_helper"

class SeasonMarkComponentTest < ViewComponent::TestCase
  test "the season is named by a tip and for screen readers, never by a title attribute" do
    render_inline(SeasonMarkComponent.new(season: 2, class: "placed", data: { season: 2 }))

    assert_selector "span.season-mark.placed[role=img][aria-label='Season 2'][data-tip='Season 2'][data-season='2']", text: "S2"
    assert_no_selector "[title]"
  end
end
