require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"
require_relative "../support/holdings"

# What only a real browser can tell of the lanes board: its layout on a desktop and the size its text is drawn at.
class LanesDuelTest < ApplicationSystemTestCase
  include SteamSignIn
  include LanesDuels
  include Holdings

  SMALLEST_TEXT = 10

  setup do
    befriended_with_decks
    @lea.update!(persona_name: "Lea")
    @hugo.update!(persona_name: "Hugo")
  end

  def open_board(duel, player)
    sign_in_browser(player.steam_id)
    resize_to(1440, 900)
    visit duel_path(token: duel.token, locale: :en)
  end

  def text_sizes_under_the_smallest
    evaluate_script(<<~JS)
      Array.from(document.querySelectorAll("#duel-board *"))
        .filter((element) => !element.closest(".visually-hidden") && element.getClientRects().length > 0)
        .filter((element) => Array.from(element.childNodes).some((node) => node.nodeType === Node.TEXT_NODE && node.textContent.trim()))
        .filter((element) => parseFloat(getComputedStyle(element).fontSize) < #{SMALLEST_TEXT})
        .map((element) => `${element.className}: ${getComputedStyle(element).fontSize}`)
    JS
  end

  def left_edges(selector) = evaluate_script("Array.from(document.querySelectorAll(#{selector.to_json}), (element) => element.getBoundingClientRect().left)")

  test "each seat of a started lanes duel reads the board on a desktop" do
    duel = duel_of(:lanes)

    { @lea => "Hugo", @hugo => "Lea" }.each do |player, name|
      using_session(name) do
        open_board(duel, player)

        assert_selector "#duel-board h1", text: "Duel against #{name}"
        assert_selector ".lanes-lane", count: 3
        assert_selector ".lanes-score__value", text: "0", count: 2
        assert_selector ".lanes-player__hand .card__cost", count: 4
        assert_operator left_edges(".lanes-lane").uniq.size, :==, 3
        assert_operator left_edges(".lanes-player__hand .card").uniq.size, :==, 4
        assert page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth")
        assert_empty text_sizes_under_the_smallest
      end
    end
  end
end
