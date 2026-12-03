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
    befriend(@lea, @hugo)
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
      assert_selector ".duel-sheet__waiting", text: "Waiting for Hugo"
      assert_selector "turbo-cable-stream-source[connected]", visible: :all, match: :first
    end
    push_streams
  end

  def shoot_from(player)
    as(player) do
      assert_selector "#duel-banner", text: "Your shot"
      find(".duel-side--mine .duel-card[data-side=mine]", match: :first).click
      wait_for_dialog_to_finish_opening("#duel-card-sheet")
      click_button "AIM"
      assert_selector "#duel-banner", text: "Aiming:"
      find(".duel-side--theirs .duel-card[data-front=true]", match: :first).click
      click_button(text: /SHOOT AT/)
    end
  end

  test "a challenge is sent, shown over the friend's screen with the cards by cost, accepted, and the shots play on both boards" do
    open_duels_for(@lea, @hugo)
    challenge_hugo

    as(@hugo) do
      assert_selector "#challenge-received dialog[open] .modal__title", text: /challenge received/i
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
    as(@lea) { assert_selector ".duel-sheet__waiting", text: "Waiting for Hugo" }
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

  test "a staked challenge shows both stakes on the friend's dialog and gives the copies back when it lapses" do
    mine = Game::Holding.create!(player_id: @lea.id, card_season_id: catalog_card_seasons(:portal_one).id, quantity: 2)
    Game::Holding.create!(player_id: @hugo.id, card_season_id: catalog_card_seasons(:rare_card_one).id, quantity: 1)
    open_duels_for(@lea, @hugo)

    as(@lea) do
      click_on "Challenge a friend"
      wait_for_dialog_to_finish_opening("#challenge-friend-sheet")
      within("#challenge-friend-sheet") do
        choose "challenge-friend-#{@hugo.token}"
        find("summary", text: "Add a stake").click
        assert_selector "#duel-stake-#{@hugo.token} input[type=number]", minimum: 2
        all("#duel-stake-#{@hugo.token} input[type=number]").first.set("2")
        all("#duel-stake-#{@hugo.token} input[type=number]").last.set("1")
        click_button "CHALLENGE"
      end
      assert_selector ".duel-sheet__waiting", text: "Waiting for Hugo"
    end
    push_streams

    as(@hugo) do
      assert_selector "#challenge-received dialog[open] .duel-stake__side", count: 2
      assert_selector ".duel-stake__quantity", text: "×2"
    end
    assert_equal 2, mine.reload.reserved

    duel = Game::Duel.sole
    travel_to 61.seconds.from_now do
      Game::DuelDeadlineJob.perform_now(duel.token, 0)
    end
    assert_equal [ "lapsed", 0 ], [ duel.reload.state, mine.reload.reserved ]
  end

  def stake_and_accept
    Game::Holding.create!(player_id: @lea.id, card_season_id: catalog_card_seasons(:portal_one).id, quantity: 2)
    Game::Holding.create!(player_id: @hugo.id, card_season_id: catalog_card_seasons(:rare_card_one).id, quantity: 1)
    open_duels_for(@lea, @hugo)
    as(@lea) do
      click_on "Challenge a friend"
      wait_for_dialog_to_finish_opening("#challenge-friend-sheet")
      within("#challenge-friend-sheet") do
        choose "challenge-friend-#{@hugo.token}"
        find("summary", text: "Add a stake").click
        assert_selector "#duel-stake-#{@hugo.token} input[type=number]", minimum: 2
        all("#duel-stake-#{@hugo.token} input[type=number]").first.set("2")
        all("#duel-stake-#{@hugo.token} input[type=number]").last.set("1")
        click_button "CHALLENGE"
      end
      assert_selector ".duel-sheet__waiting", text: "Waiting for Hugo"
    end
    push_streams
    as(@hugo) do
      wait_for_dialog_to_finish_opening("#challenge-received-dialog")
      find_button("Accept").execute_script("this.click()")
      assert_selector ".duel-sheet__waiting", text: "You accepted"
    end
    push_streams
  end

  test "the challenger sees the accepted deck's cards and launches the staked duel" do
    stake_and_accept

    as(@lea) do
      assert_selector ".duel-challenge__card", count: 8
      click_button "LAUNCH THE DUEL"
      assert_selector "#duel-board"
    end
    assert_equal "active", Game::Duel.sole.state
    assert_equal 3, Game::Holding.where(player_id: [ @lea.id, @hugo.id ]).sum(:reserved)
  end

  test "the challenger withdraws an accepted staked challenge and both sides are released" do
    stake_and_accept

    as(@lea) do
      click_button "Withdraw the challenge"
      assert_no_selector ".duel-challenge__card"
    end
    assert_equal [ "cancelled", 0 ], [ Game::Duel.sole.state, Game::Holding.where(player_id: [ @lea.id, @hugo.id ]).sum(:reserved) ]
  end

  test "a trade played double or nothing reaches the proposer as a challenge and closes when the duel starts" do
    mine = Game::Holding.create!(player_id: @lea.id, card_season_id: catalog_card_seasons(:portal_one).id, quantity: 2)
    theirs = Game::Holding.create!(player_id: @hugo.id, card_season_id: catalog_card_seasons(:rare_card_one).id, quantity: 1)
    trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { theirs.card_season_id => 1 }, request: { mine.card_season_id => 1 }).value!
    open_duels_for(@hugo)
    as(@lea) do
      sign_in_browser(@lea.steam_id)
      visit trade_path(token: trade.token, locale: :en)
      click_button "Duel"
      assert_selector ".duel-sheet__waiting", text: "Waiting for Hugo"
    end
    push_streams

    as(@hugo) do
      wait_for_dialog_to_finish_opening("#challenge-received-dialog")
      assert_selector "#challenge-received-title", text: /lea offers double or nothing on your trade\./i
      find_button("Accept").execute_script("this.click()")
      assert_selector ".duel-sheet__waiting", text: "You accepted"
    end
    push_streams

    as(@lea) do
      click_button "LAUNCH THE DUEL"
      assert_selector "#duel-board"
    end
    assert_equal [ "active", "duelled", 2 ], [ Game::Duel.sole.state, trade.reload.status, Game::Holding.where(player_id: [ @lea.id, @hugo.id ]).sum(:reserved) ]
  end
end
