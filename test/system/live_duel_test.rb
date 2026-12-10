require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"
require_relative "../support/shooting_duels"

# Two browsers, two friends: one challenges from the Duels screen, the other answers in the dialog over the screen
# they are on, and the accepted duel opens on both boards.
class LiveDuelTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include SteamSignIn
  include LiveDuels
  include ShootingDuels

  PHONE = [ 390, 844 ].freeze

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @lea.update!(persona_name: "Lea")
    @hugo.update!(persona_name: "Hugo")
    shooting_deck(@lea, name: "Lea deck")
    shooting_deck(@hugo, name: "Hugo deck")
    befriend_online(@lea, @hugo)
  end

  def sessions = { @lea => "lea", @hugo => "hugo" }

  def as(player, &)
    using_session(sessions.fetch(player)) do
      resize_to(*PHONE)
      block_given? ? yield : nil
    end
  end

  def open_duels_for(*players)
    players.each do |player|
      as(player) do
        sign_in_browser(player.steam_id)
        visit duels_path(locale: :en)
        assert_selector "turbo-cable-stream-source[connected]", visible: :all, match: :first
      end
    end
  end

  def push_streams = perform_enqueued_jobs(only: [ PlayerStreamJob, DuelStreamJob ])

  def await_seat_streams
    [ @lea, @hugo ].each { |player| as(player) { assert_selector "turbo-cable-stream-source[channel=DuelSeatChannel][connected]", visible: :all } }
  end

  def challenge_hugo
    as(@lea) do
      click_on "Challenge a friend"
      wait_for_dialog_to_finish_opening("#challenge-friend-sheet")
      within("#challenge-friend-sheet") do
        choose "challenge-friend-#{@hugo.token}"
        click_button "CHALLENGE"
      end
      assert_selector "#challenge-sent", text: "Waiting for Hugo"
      assert_selector "turbo-cable-stream-source[connected]", visible: :all, match: :first
    end
    push_streams
  end

  def shoot_from(player)
    as(player) do
      assert_selector "#duel-banner", text: /Your shot/i
      eventually("the hand has settled") { evaluate_script("[...document.querySelectorAll('.duel-card')].every((card) => card.getAnimations().length === 0)") }
      find(".duel-side--mine .duel-card[data-side=mine]", match: :first).click
      assert_selector "#duel-banner", text: "Aiming:"
      find(".duel-side--theirs .duel-card[data-front=true]", match: :first).click
    end
  end

  test "a challenge is sent, shown over the friend's screen with the cards by cost, accepted, and the shots play on both boards" do
    open_duels_for(@lea, @hugo)
    challenge_hugo

    as(@hugo) do
      assert_selector "#challenge-received dialog[open] .duel-offer__title", text: /challenge received/i
      assert_selector ".duel-challenge__card", count: 8
      assert_no_text "Lea deck"
      wait_for_dialog_to_finish_opening("#challenge-received-dialog")
      click_button "Accept"
      assert_selector "#duel-board"
    end
    push_streams
    as(@lea) { assert_selector "#duel-board" }
    await_seat_streams

    duel = Game::Duel.sole
    assert_equal "active", duel.state
    order = [ duel.shooter == "challenger" ? @lea : @hugo ]
    order << (order.first == @lea ? @hugo : @lea)
    shoot_from(order.first)
    eventually("the first shot is written") { duel.reload.shots.count == 1 }
    push_streams
    shoot_from(order.last)
    eventually("the second shot is written") { duel.reload.shots.count == 2 }
  end

  def pushed_until(message, &condition)
    page.document.synchronize(15, errors: [ Capybara::ExpectationNotMet ]) do
      push_streams
      raise Capybara::ExpectationNotMet, message unless condition.call
    end
  end

  test "a shooter who leaves and comes back updates the other board and its clock without a reload" do
    open_duels_for(@lea, @hugo)
    challenge_hugo
    as(@hugo) do
      assert_selector "#challenge-received dialog[open]"
      wait_for_dialog_to_finish_opening("#challenge-received-dialog")
      click_button "Accept"
      assert_selector "#duel-board"
    end
    push_streams
    as(@lea) { assert_selector "#duel-board" }
    await_seat_streams
    duel = Game::Duel.sole
    leaver, watcher = duel.shooter == "challenger" ? [ @lea, @hugo ] : [ @hugo, @lea ]

    as(leaver) do
      execute_script("window.Turbo.visit(arguments[0])", duels_path(locale: :en))
      assert_no_selector "#duel-board"
    end
    as(watcher) do
      pushed_until("the departure should show") { has_css?(".duel-banner--away", wait: 0) && has_css?(".duel-clock-ring__seconds", text: /\A([1-5]\d|60) s\z/, wait: 0) }
    end

    as(leaver) { visit duel_path(token: duel.token, locale: :en) }
    as(watcher) do
      pushed_until("the return should show") { has_no_css?(".duel-banner--away", wait: 0) && has_css?(".duel-clock-ring__seconds", text: /\A([12]?\d|3[0-3]) s\z/, wait: 0) }
    end
  end

  test "a deck edited once the duel is accepted changes nothing on either board" do
    open_duels_for(@lea, @hugo)
    challenge_hugo
    as(@hugo) do
      assert_selector "#challenge-received dialog[open]"
      wait_for_dialog_to_finish_opening("#challenge-received-dialog")
      click_button "Accept"
      assert_selector "#duel-board"
    end
    push_streams
    as(@lea) { assert_selector "#duel-board" }
    await_seat_streams

    Game::DeckCard.of_player(@lea.id).delete_all
    Game::DeckCard.of_player(@hugo.id).delete_all

    [ @lea, @hugo ].each do |player|
      as(player) do
        visit duel_path(token: Game::Duel.sole.token, locale: :en)
        assert_selector ".duel-side--mine .duel-card", minimum: 4
      end
    end
  end

  test "a refusal closes the friend's dialog and leaves the challenger's page and duel as they were" do
    open_duels_for(@lea, @hugo)
    challenge_hugo
    duel = Game::Duel.sole
    as(@hugo) { assert_selector "#challenge-received dialog[open]" }
    pushed_before = ActionCable.server.pubsub.broadcasts(PlayerStream.name(@lea, :en)).size

    as(@hugo) do
      wait_for_dialog_to_finish_opening("#challenge-received-dialog")
      click_button "Refuse"
    end
    push_streams

    as(@hugo) { assert_no_selector "#challenge-received dialog" }
    as(@lea) { assert_selector "#challenge-sent", text: "Waiting for Hugo" }
    assert_equal pushed_before, ActionCable.server.pubsub.broadcasts(PlayerStream.name(@lea, :en)).size
    assert_equal [ "challenged", 0 ], [ duel.reload.state, duel.move_number ]
  end

  test "the Duels screen lists the challenge sent as waiting, then the live duel to resume, on a phone and a desktop" do
    open_duels_for(@lea, @hugo)
    challenge_hugo
    as(@lea) do
      visit duels_path(locale: :en)
      assert_selector "#duel-waiting-heading", text: "WAITING · 1"
      assert_button "CANCEL"
    end
    as(@hugo) do
      visit duels_path(locale: :en)
      assert_selector "#duel-to-play-heading", text: "YOUR MOVE · 1"
      assert_link "ANSWER", visible: :all
      wait_for_dialog_to_finish_opening("#challenge-received-dialog")
      click_button "Accept"
      assert_selector "#duel-board"
    end
    push_streams

    [ @lea, @hugo ].each do |player|
      as(player) do
        visit duels_path(locale: :en)
        assert_selector "#duel-to-play-heading", text: "YOUR MOVE · 1"
        assert_link "RESUME"
        assert_no_selector "#duel-waiting-heading"
        resize_to(1400, 900)
        assert_link "RESUME"
        resize_to(*PHONE)
      end
    end
  end

  test "the waiting sheet says the friend did not answer in time once the challenge lapses, and opens the form again" do
    open_duels_for(@lea, @hugo)
    challenge_hugo
    duel = Game::Duel.sole

    travel_to 61.seconds.from_now do
      Game::DuelDeadlineJob.perform_now(duel.token, 0)
    end
    push_streams

    as(@lea) do
      assert_selector "#challenge-sent", text: "Hugo did not answer in time."
      click_button "Challenge someone else"
      within("#challenge-friend-sheet") { assert_button "CHALLENGE" }
    end
    assert_equal "lapsed", duel.reload.state
  end

  test "closing the sheet of a live challenge cancels it" do
    open_duels_for(@lea, @hugo)
    challenge_hugo
    duel = Game::Duel.sole

    as(@lea) do
      within("#challenge-friend-sheet") { find(".modal__close").click }
      assert_no_selector "#challenge-friend-sheet[open]"
    end

    eventually("the challenge is cancelled") { duel.reload.state == "cancelled" }
  end

  test "a trade played as a duel: proposed by its receiver, accepted by its proposer, locked while the duel runs" do
    mine = Game::Holding.create!(player_id: @lea.id, card_season_id: catalog_card_seasons(:portal_one).id, quantity: 2)
    theirs = Game::Holding.create!(player_id: @hugo.id, card_season_id: catalog_card_seasons(:rare_card_one).id, quantity: 1)
    trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { theirs.card_season_id => 1 }, request: { mine.card_season_id => 1 }).value!

    as(@lea) do
      sign_in_browser(@lea.steam_id)
      visit trade_path(token: trade.token, locale: :en)
      click_button "Propose a duel"
      wait_for_dialog_to_finish_opening("#trade-duel-sheet")
      within("#trade-duel-sheet") do
        assert_selector ".modal__title", text: /propose a duel to hugo/i
        assert_selector "input[name=mode][value=live][disabled]", visible: :all
        click_button "Propose the duel"
      end
      assert_selector ".trade-duel", text: /duel proposed to hugo/i
      assert_button "Withdraw the duel"
    end

    as(@hugo) do
      sign_in_browser(@hugo.steam_id)
      visit trade_path(token: trade.token, locale: :en)
      assert_selector ".trade-duel", text: /duel proposed by lea/i
      click_button "Accept the duel"
      assert_selector ".trade-duel", text: /duel in progress against lea/i
      assert_selector ".trade-card__stake", text: "AT STAKE", minimum: 2
      assert_no_button "Cancel the proposal"
    end

    duel = Game::Duel.sole
    assert_equal [ "active", "deferred", "duelled", 2 ], [ duel.state, duel.mode, trade.reload.status, Game::Holding.where(player_id: [ @lea.id, @hugo.id ]).sum(:reserved) ]
  end

  test "refusing a trade's duel hands the trade back to its receiver" do
    mine = Game::Holding.create!(player_id: @lea.id, card_season_id: catalog_card_seasons(:portal_one).id, quantity: 2)
    theirs = Game::Holding.create!(player_id: @hugo.id, card_season_id: catalog_card_seasons(:rare_card_one).id, quantity: 1)
    trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { theirs.card_season_id => 1 }, request: { mine.card_season_id => 1 }).value!
    Game::ChallengeFromTrade.new.call(player: @lea, trade_id: trade.id, days: 2).value!

    as(@hugo) do
      sign_in_browser(@hugo.steam_id)
      visit trade_path(token: trade.token, locale: :en)
      click_button "Refuse the duel"
      assert_no_selector ".trade-duel"
      assert_text "Waiting for Lea's answer."
    end

    assert_equal [ "cancelled", "open", 0 ], [ Game::Duel.sole.state, trade.reload.status, mine.reload.reserved ]
  end
end
