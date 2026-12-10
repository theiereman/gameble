require "application_system_test_case"
require_relative "../support/steam_sign_in"

# The header's bell over a live connection: its count raised by a new trade or
# friend request and lowered for good once a line's target page is opened, and
# the same element kept through a Turbo navigation.
class BellTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include SteamSignIn

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @max = accounts_players(:administrator)
    @lea.update!(persona_name: "Lea")
    @max.update!(persona_name: "Max")
    Game::Invitation.create!(sender_id: @max.id, recipient_id: @hugo.id, status: "pending")
  end

  def sign_in
    sign_in_browser(@hugo.steam_id)
  end

  def assert_count(count)
    assert_selector ".bell__count", exact_text: count.to_s
    assert_selector ".bell__button .visually-hidden", exact_text: "What is new, #{count} unseen", visible: :all
  end

  def open_bell
    find(".bell__button").click
    assert_selector "#bell-panel:popover-open"
  end

  def signal(topic)
    PlayerStreamJob.perform_now([ { player_id: @hugo.id, topic: } ])
  end

  def propose_trade
    low, high = [ @hugo.id, @lea.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
    portal = catalog_card_seasons(:portal_one).id
    depths = catalog_card_seasons(:rare_card_one).id
    Game::Holding.create!(player_id: @hugo.id, card_season_id: portal, quantity: 2, reserved: 0)
    Game::Holding.create!(player_id: @lea.id, card_season_id: depths, quantity: 1, reserved: 0)
    trade = Game::ProposeTrade.new.call(player: @lea, recipient: @hugo, offer: { depths => 1 }, request: { portal => 1 }).value!
    perform_enqueued_jobs(only: PlayerStreamJob)
    trade
  end

  test "new lines raise the count live; a line clears once its target is opened, by the line or not, and stays cleared through a reload" do
    sign_in
    assert_count 3
    assert_selector "turbo-cable-stream-source[connected]", visible: :all

    trade = propose_trade
    assert_count 4
    ines = Accounts::Player.create!(steam_id: "76561198000009999", persona_name: "Ines")
    Game::Invitation.create!(sender_id: ines.id, recipient_id: @hugo.id, status: "pending")
    signal("friends")
    assert_count 5

    open_bell
    within("#bell-panel") do
      assert_selector ".bell__line", count: 5
      assert_link href: "/en/booster", text: /Your daily capsule is ready/
      assert_link href: "/en#community-goal", text: /This week's mission/
      click_link href: "/en/trades/#{trade.token}", text: /Lea awaits your answer to a trade/
    end
    assert_current_path "/en/trades/#{trade.token}"
    assert_count 4

    visit friends_path(locale: :en)
    assert_count 2
    visit library_path(locale: :en)
    assert_count 2
    open_bell
    within("#bell-panel") do
      assert_selector ".bell__line", count: 2
      assert_no_link href: "/en/friends"
      assert_no_link href: "/en/trades/#{trade.token}"
    end

    @max.update!(persona_name: "Maxime")
    signal("friends")
    assert_selector "#bell-items .bell__line", text: /Maxime invites you/, visible: :all
    within("#bell-panel") { assert_selector ".bell__line", count: 2 }
    assert_count 2
  end

  test "the bell stays the same element through a Turbo navigation, keeping its count without asking for its lines again" do
    sign_in
    assert_count 3
    page.execute_script("document.querySelector('.bell').dataset.kept = 'yes'")
    page.execute_script("window.addEventListener('turbo:before-fetch-request', (event) => { if (event.detail.url.pathname === '/en/bell') document.body.dataset.bellFetched = 'yes' })")

    page.execute_script("Turbo.visit('/en/friends')")
    assert_current_path "/en/friends"
    assert_selector ".bell[data-kept='yes']"
    assert_count 2
    assert_no_selector "body[data-bell-fetched]"
  end
end
