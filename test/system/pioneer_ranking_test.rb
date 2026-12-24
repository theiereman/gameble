require "application_system_test_case"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/accounts/test/support/player_records"
require_relative "../../app/domains/game/test/support/discoveries"

# The pioneer ranking: the viewer's place pinned while their row is off
# screen leads to that row on its page, and a period option half scrolled
# away reloads the ranking in place, keeping the scroll, the search and the
# focus; on a phone the switch, the search, the place and the board stack.
class PioneerRankingTest < ApplicationSystemTestCase
  include GameSets
  include SteamSignIn
  include PlayerRecords
  include Discoveries

  setup do
    @player = accounts_players(:player)
    @player.update!(persona_name: "Hugo")
    _season, cards = published_cards(109)
    54.times do |index|
      pioneer = create_player(steam_id: (76561197960800000 + index).to_s, persona_name: "Pioneer #{index}")
      discover(pioneer, cards[index * 2, 2])
    end
    discover(@player, cards[108])
    mock_steam_sign_in(@player.steam_id)
  end

  def discover(player, card_season_ids)
    discoveries!(player, card_season_ids)
  end

  def link_position = evaluate_script("getComputedStyle(document.querySelector('.pioneer-place__link')).position")

  def focused_id = evaluate_script("document.activeElement.id")

  def assert_focused(selector)
    eventually("the focus is not on #{selector}") { evaluate_script("document.activeElement?.matches(#{selector.to_json})") }
  end

  def rects(selector)
    evaluate_script("[...document.querySelectorAll(#{selector.to_json})].map((node) => " \
      "{ const box = node.getBoundingClientRect(); return { top: Math.round(box.top), bottom: Math.round(box.bottom) } })")
  end

  test "the pinned place loads the viewer's page and focuses their row" do
    sign_in_browser
    resize_to(1280, 800)

    visit pioneer_ranking_path(locale: :en)

    link = find(".pioneer-place.pioneer-place--pinned a.pioneer-place__link", text: "Your place: #55, 1 discovery, go to my row")
    eventually("the place link is pinned to the viewport") { link_position == "fixed" }
    link.click

    assert_selector "li#pioneer-ranking-me.player-row--own", text: "Hugo"
    eventually("the viewer's row holds focus") { focused_id == "pioneer-ranking-me" }
  end

  test "a period option half scrolled away reloads the ranking in place, keeping the scroll, the search and the focus; on a phone it all stacks" do
    sign_in_browser
    resize_to(1280, 560)
    visit pioneer_ranking_path(locale: :en, q: "Pioneer")
    assert_selector "#pioneer-ranking-rows li.player-row", count: 50
    half_hidden = evaluate_script("Math.round(document.querySelector('#pioneer-ranking-periods').getBoundingClientRect().top + scrollY + 8)")
    execute_script("window.scrollTo(0, #{half_hidden})")
    eventually("the page should scroll") { evaluate_script("window.scrollY") == half_hidden }
    execute_script("document.querySelector('.pioneer-ranking').dataset.kept = ''")

    find("#pioneer-ranking-periods button", text: /\AThis week\z/i).click

    assert_selector "#pioneer-ranking-periods button[aria-pressed=true]", text: /\AThis week\z/i
    assert_selector ".org-place__kicker", text: /\AYour place · This week\z/i
    eventually("the address should keep the week and the search") { current_url.include?("seasons=week") && current_url.include?("q=Pioneer") }
    assert_focused "#pioneer-ranking-periods button[aria-pressed=true]"
    assert_selector ".pioneer-ranking[data-kept]"
    assert_equal half_hidden, evaluate_script("window.scrollY")

    resize_to(390, 844)
    stack = "#pioneer-ranking-periods, #pioneer-ranking-search, .org-place, .register__board"
    key_side = 6
    eventually("the switch, the search over the side of its keys, the place and the board should stack") do
      rects(stack).each_cons(2).all? { |above, below| below["top"] >= above["bottom"] - key_side }
    end
    assert evaluate_script("document.documentElement.scrollWidth <= window.innerWidth"), "the phone screen should not scroll sideways"
  end
end
