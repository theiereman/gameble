require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"
require_relative "../support/holdings"

# What only a real browser can tell of the lanes board: its layout on a desktop, the size its text is drawn at, a real
# pointer drag, focus under real keys and the boards pushed to both seats.
class LanesDuelTest < ApplicationSystemTestCase
  include SteamSignIn
  include LanesDuels
  include Holdings
  include ActiveJob::TestHelper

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

  def hands_of(duel)
    %i[challenger opponent].each do |role|
      duel[:"#{role}_cards"] = duel.snapshot(role).map.with_index { |card, index| card.merge(attack: [ 1, 1, 6, 9 ].fetch(index, 1), defence: [ 1, 1, 2, 3 ].fetch(index, 1)) }
    end
    duel.save!
  end

  def seat(player)
    using_session(player.persona_name) { yield }
  end

  def push_streams = perform_enqueued_jobs(only: DuelStreamJob)

  def hand_card(index) = find("[data-focus-key='hand:#{index}']")

  def lane(number) = find(".lanes-lane[data-lane='#{number}']")

  def drag_to_lane(index, number)
    page.driver.browser.action.move_to(hand_card(index).native).click_and_hold.move_to(lane(number).native).release.perform
  end

  def focused = page.driver.browser.switch_to.active_element

  def assert_focus_kept = assert_not_equal("body", focused.tag_name)

  test "one seat lays out by drag, the other by keyboard, and both read the same revealed turn" do
    duel = rigged_lanes_duel(challenger: [ 1, 1 ], opponent: [ 1, 1 ])
    hands_of(duel)
    [ @lea, @hugo ].each do |player|
      seat(player) do
        open_board(duel, player)
        resize_to(1440, 1400)
        assert_selector "turbo-cable-stream-source[channel=DuelSeatChannel][connected]", visible: :all
      end
    end

    seat(@lea) do
      drag_to_lane(3, 1)
      assert_selector ".lanes-lane[data-lane='1'] .lanes-card--laid", count: 1
      assert_selector ".lanes-player__budget", text: "BUDGET 13 / 20"
      drag_to_lane(2, 2)
      assert_selector ".lanes-score__notice", text: "Over budget: 7 points left this turn."
      assert_no_selector ".lanes-lane[data-lane='2'] .lanes-card--laid"

      hand_card(0).click
      assert_selector ".lanes-board__targets button", count: 3
      find(".lanes-card--laid button").click
      assert_no_selector ".lanes-card--laid"
      assert_selector ".lanes-player__budget", text: "BUDGET 0 / 20"

      [ [ 0, 1 ], [ 1, 2 ], [ 2, 3 ] ].each { |index, number| drag_to_lane(index, number) }
      drag_to_lane(3, 1)
      assert_selector ".lanes-score__notice", text: "Three cards a turn: take a placed card back."
      assert_selector ".lanes-card--laid", count: 3
      assert_empty text_sizes_under_the_smallest

      click_button "REVEAL"
      assert_selector ".lanes-player__reveal.button--ready", text: "READY"
      assert_selector ".lanes-card--committed", count: 3
      assert_focus_kept
    end
    push_streams

    seat(@hugo) do
      assert_selector ".lanes-board__ready", text: "READY"
      hand_card(0).send_keys(:enter)
      assert_equal "lane:1", focused.attribute("data-focus-key")
      focused.send_keys(:arrow_right)
      focused.send_keys(:enter)
      assert_selector ".lanes-lane[data-lane='2'] .lanes-card--laid", count: 1
      assert_equal "hand:1", focused.attribute("data-focus-key")
      focused.send_keys(:enter)
      focused.send_keys(:escape)
      assert_equal "hand:1", focused.attribute("data-focus-key")
      click_button "REVEAL"
      assert_selector ".lanes-board__turn", text: "Turn 2 / 4"
      assert_focus_kept
    end
    push_streams

    { @lea => [ 3, 1 ], @hugo => [ 1, 3 ] }.each do |player, (mine, theirs)|
      seat(player) do
        assert_selector ".lanes-board__turn", text: "Turn 2 / 4"
        assert_selector ".lanes-lane__side--mine .card", count: mine
        assert_selector ".lanes-lane__side--theirs .card", count: theirs
        assert_focus_kept if player == @lea
      end
    end
  end
end
