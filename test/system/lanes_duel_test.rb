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
  STAGING_WAIT = 20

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

  def drag_placed_to(target)
    card = find(".lanes-card--laid button")
    page.driver.browser.action.move_to(card.native).click_and_hold.move_to(target.native).release.perform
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
      drag_placed_to(lane(3))
      assert_selector ".lanes-lane[data-lane='3'] .lanes-card--laid", count: 1
      drag_placed_to(find(".lanes-player__hand"))
      assert_no_selector ".lanes-card--laid"
      assert_selector ".lanes-player__budget", text: "BUDGET 0 / 20"
      drag_to_lane(3, 1)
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
      assert_equal "laid:0", focused.attribute("data-focus-key")
      hand_card(1).send_keys(:enter)
      focused.send_keys(:escape)
      assert_equal "hand:1", focused.attribute("data-focus-key")
      click_button "REVEAL"
      assert_selector ".lanes-board__turn", text: "Turn 2 / 4", wait: STAGING_WAIT
      assert_focus_kept
    end
    push_streams

    { @lea => [ 3, 1 ], @hugo => [ 1, 3 ] }.each do |player, (mine, theirs)|
      seat(player) do
        assert_selector ".lanes-board__turn", text: "Turn 2 / 4", wait: STAGING_WAIT
        assert_selector ".lanes-lane__side--mine .card", count: mine
        assert_selector ".lanes-lane__side--theirs .card", count: theirs
        assert_focus_kept if player == @lea
      end
    end
  end

  def commit(player, duel, card, lane)
    result = Game::PlaceCards.new.call(player:, token: duel.token, turn: 1, cards: [ { card:, lane: } ])
    assert_predicate result, :success?
    push_streams
  end

  def other_hand = all(".lanes-opponent__card").map { it["aria-label"] }

  def assert_worn_details
    assert_selector "#lanes-card-sheet[open] .lanes-details__figures", text: /DEF AT THE START\s*2/i
    assert_selector "#lanes-card-sheet[open] .lanes-details__figures", text: /DEF\s*1/
  end

  test "the other hand holds until the reveal, the pile reads by title, the journal fills and a worn card opens" do
    duel = rigged_lanes_duel(challenger: [ 1, 1 ], opponent: [ 1, 1 ])
    open_board(duel, @hugo)
    assert_selector "turbo-cable-stream-source[channel=DuelSeatChannel][connected]", visible: :all

    titles = all(".lanes-player__drawn-title").map(&:text)
    assert_equal [ 4, titles.sort ], [ titles.size, titles ]
    before = other_hand
    assert_equal 4, before.size
    assert_no_selector ".lanes-journal__row"
    assert_operator left_edges(".lanes-opponent").first, :>, left_edges(".lanes-board__main").first

    commit(@lea, duel, 0, 1)
    assert_selector ".lanes-board__ready", text: "READY"
    assert_equal before, other_hand

    commit(@hugo, duel, 0, 1)
    assert_selector ".lanes-board__turn", text: "Turn 2 / 4", wait: STAGING_WAIT
    assert_no_selector "#duel-board[data-staging]", wait: STAGING_WAIT
    assert_selector ".lanes-journal__row", count: 1
    assert_not_equal before, other_hand
    assert_empty text_sizes_under_the_smallest

    worn = "[data-card-key='mine:0']"
    find(worn).click
    assert_worn_details
    focused.send_keys(:escape)
    assert_no_selector "#lanes-card-sheet[open]"
    assert_equal "mine:0", focused.attribute("data-card-key")
    focused.send_keys(:enter)
    assert_worn_details
    assert page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth")
  end

  def played_to_the_last_turn
    duel = rigged_lanes_duel(challenger: [ 10, 1 ], opponent: [ 1, 3 ])
    [ 1, 2, 3 ].each do |turn|
      [ @lea, @hugo ].each do |player|
        result = Game::PlaceCards.new.call(player:, token: duel.token, turn:, cards: [ { card: turn - 1, lane: turn } ])
        assert_predicate result, :success?
      end
    end
    [ @lea, @hugo ].each { |player| Game::SeeDuelTurns.new.call(player:, token: duel.token, turn: 3).value! }
    duel
  end

  def final_scores
    assert_no_selector "[data-lanes-result][data-counting]"
    all(".lanes-result__figure").map(&:text)
  end

  test "a duel played to its fourth turn reads its result in both seats and offers a rematch" do
    duel = played_to_the_last_turn
    [ @lea, @hugo ].each do |player|
      seat(player) do
        open_board(duel, player)
        resize_to(1440, 1400)
        assert_selector "turbo-cable-stream-source[channel=DuelSeatChannel][connected]", visible: :all
      end
    end
    go_online(@hugo)

    [ @lea, @hugo ].each do |player|
      seat(player) do
        hand_card(3).send_keys(:enter)
        focused.send_keys(:enter)
        click_button "REVEAL"
        assert_selector player == @lea ? ".lanes-player__reveal.button--ready" : "#duel-board[data-result]"
      end
      push_streams
    end

    scores = seat(@lea) do
      assert_selector "#lanes-result-heading", text: "Win against Hugo", wait: STAGING_WAIT
      assert_equal "lanes-result-heading", focused.attribute("id")
      assert_selector ".lanes-result .duel-capsule__link", text: "DUEL CAPSULE WON"
      assert_selector ".lanes-result__record", text: "You 1 – 0 Hugo"
      assert_no_selector ".lanes-board__table"
      assert_empty text_sizes_under_the_smallest
      assert page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth")
      final_scores
    end
    seat(@hugo) do
      assert_selector "#lanes-result-heading", text: "Loss against Lea", wait: STAGING_WAIT
      assert_equal "lanes-result-heading", focused.attribute("id")
      assert_equal scores.reverse, final_scores
    end

    seat(@lea) do
      find(".lanes-result__rematch button[aria-label='Rematch Hugo']").click
      assert_current_path duels_path(locale: :en)
    end
    assert_not_equal duel.token, Game::PendingChallenge.received(@hugo).token
  end

  def record_the_staging
    execute_script(<<~JS)
      window.staging = []
      window.animations = 0
      const animate = Element.prototype.animate
      Element.prototype.animate = function (...options) {
        window.animations += 1
        return animate.apply(this, options)
      }
      const staged = (node) => node.closest(".lanes-board__table--staged")
      new MutationObserver((mutations) => {
        for (const { type, target, addedNodes, removedNodes } of mutations) {
          if (type === "attributes") {
            if (!target.hidden && target.matches(".lanes-lane__frame")) window.staging.push("lane")
            if (!target.hidden && target.matches(".lanes-stage__flash")) window.staging.push("flash")
            continue
          }
          for (const node of addedNodes)
            if (node.nodeType === 1 && node.matches(".card__duel-value--worn") && staged(target)) window.staging.push("worn")
          for (const node of removedNodes)
            if (node.nodeType === 1 && node.matches(".lanes-card[data-out]")) window.staging.push("out")
        }
      }).observe(document.body, { subtree: true, childList: true, attributes: true, attributeFilter: ["hidden"] })
    JS
  end

  def watch_a_reveal(reduced:)
    duel = rigged_lanes_duel(challenger: [ 10, 1 ], opponent: [ 1, 3 ])
    open_board(duel, @lea)
    assert_selector "turbo-cable-stream-source[channel=DuelSeatChannel][connected]", visible: :all
    execute_script("document.documentElement.dataset.motion = 'reduced'") if reduced
    record_the_staging

    play_lanes_turn(duel, challenger: [ [ 0, 1 ], [ 1, 2 ] ], opponent: [ [ 0, 1 ], [ 1, 3 ] ])
    DuelStreamJob.perform_now(duel.id)

    assert_selector "#duel-board[data-staging]"
    assert_no_selector "#duel-board[data-staging]", wait: STAGING_WAIT
    assert_equal %w[1 14], all(".lanes-score__value").map(&:text)
    assert_selector ".lanes-board__turn", text: "Turn 2 / 4"
    assert_selector ".lanes-lane__side--mine .card", count: 2
    assert_selector ".lanes-lane__side--theirs .card", count: 1
    assert_selector ".lanes-lane__side--mine .visually-hidden", text: "DEF 1 of 2", visible: :all
    evaluate_script("window.staging")
  end

  def assert_wear_after_the_last_lane(events)
    last_lane = events.rindex("lane")
    assert_equal 3, events.count("lane"), events.inspect
    assert_operator last_lane, :<, events.index("worn"), events.inspect
    assert_operator last_lane, :<, events.index("out"), events.inspect
  end

  test "an open board plays the reveal, worn figures and the card going out after the last lane" do
    events = watch_a_reveal(reduced: false)

    assert_wear_after_the_last_lane(events)
    assert_includes events, "flash"
    assert_operator evaluate_script("window.animations"), :>, 0

    visit current_path
    assert_selector "#duel-board"
    assert_no_selector "#duel-board[data-staging]"
    assert_no_selector "[data-duel-lanes-target=replay]", visible: :all
  end

  test "with motion reduced the reveal ends on the same board with nothing shaking or flashing" do
    events = watch_a_reveal(reduced: true)

    assert_wear_after_the_last_lane(events)
    assert_not_includes events, "flash"
    assert_equal 0, evaluate_script("window.animations")
  end

  def live_board_of(duel, player)
    open_board(duel, player)
    assert_selector "turbo-cable-stream-source[channel=DuelSeatChannel][connected]", visible: :all
  end

  # A duel nobody has opened yet, so that opening it does not restart its turn clock.
  def unopened_duel
    rigged_lanes_duel(challenger: [ 1, 1 ], opponent: [ 1, 1 ]).tap { |duel| duel.seats.each { it.update!(present_until: nil) } }
  end

  def place_for(player, duel, turn:, card:, lane:)
    Game::PlaceCards.new.call(player:, token: duel.token, turn:, cards: [ { card:, lane: } ]).value!
  end

  def end_the_turn_clock(duel) = duel.reload.update!(move_deadline_at: 5.seconds.ago)

  test "at 0 s of the turn clock the card laid out is sent and shows revealed" do
    duel = unopened_duel
    place_for(@hugo, duel, turn: 1, card: 0, lane: 1)
    duel.reload.update!(move_deadline_at: 8.seconds.from_now)

    live_board_of(duel, @lea)
    assert_selector ".lanes-clock[data-alert] .lanes-clock__seconds", text: /\A\d s\z/
    drag_to_lane(0, 2)
    assert_selector ".lanes-card--laid", count: 1

    assert_selector ".lanes-board__turn", text: "Turn 2 / 4", wait: STAGING_WAIT
    assert_selector ".lanes-lane[data-lane='2'] .lanes-lane__side--mine .card", count: 1
  end

  test "a player who places nothing is warned, and twice in a row reads that time ran out" do
    duel = unopened_duel
    place_for(@hugo, duel, turn: 1, card: 0, lane: 1)
    live_board_of(duel, @lea)
    assert_no_selector ".lanes-score__warning"

    end_the_turn_clock(duel)
    Game::RevealOverdueTurn.new.call(token: duel.token, turn: 1).value!
    place_for(@hugo, duel, turn: 2, card: 1, lane: 2)
    push_streams

    assert_selector ".lanes-score__warning", text: "Empty turn: one more and you lose the duel.", wait: STAGING_WAIT
    assert_empty text_sizes_under_the_smallest

    end_the_turn_clock(duel)
    Game::RevealOverdueTurn.new.call(token: duel.token, turn: 2).value!
    push_streams

    assert_selector "#lanes-result-heading", text: /Defeat: time ran out/i, wait: STAGING_WAIT
  end

  test "a friend who leaves is waited for on screen, then the duel is won by forfeit" do
    duel = rigged_lanes_duel(challenger: [ 1, 1 ], opponent: [ 1, 1 ])
    [ @lea, @hugo ].each { |player| seat(player) { live_board_of(duel, player) } }
    place_for(@lea, duel, turn: 1, card: 0, lane: 1)
    push_streams

    seat(@hugo) { visit "about:blank" }
    duel.seat_of(@hugo).update!(present_until: 1.second.ago)
    Game::NoteDuelPresence.new.call(stream_key: duel.seat_of(@lea).stream_key).value!
    push_streams

    seat(@lea) do
      assert_selector ".lanes-score__lost", text: /Hugo's connection lost…\s*\d+ s/
      assert_selector ".lanes-clock"
      assert_empty text_sizes_under_the_smallest
    end

    duel.seat_of(@hugo).update!(present_until: 70.seconds.ago)
    end_the_turn_clock(duel)
    Game::ForfeitByAbsence.new.call(token: duel.token, turn: 1).value!
    push_streams

    seat(@lea) { assert_selector "#lanes-result-heading", text: /VICTORY BY FORFEIT/i, wait: STAGING_WAIT }
  end
end
