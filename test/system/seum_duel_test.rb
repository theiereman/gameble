require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"
require_relative "../support/shooting_duels"
require_relative "../support/holdings"

class SeumDuelTest < ApplicationSystemTestCase
  include SteamSignIn
  include LiveDuels
  include ShootingDuels
  include Holdings

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea)
    shooting_deck(@hugo)
    befriend(@lea, @hugo)
    Game::DuelSeum.create!(player_id: @lea.id, opponent_id: @hugo.id, notches: 3)
  end

  test "a full gauge is spent from the board for twenty more points on the shot" do
    resize_to(390, 844)
    duel = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!
    duel = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number, first: :challenger).value!
    duel = rig(duel, challenger: Array.new(8) { [ 10, 5 ] }, opponent: Array.new(8) { [ 1, 1 ] })
    duel.update!(move_deadline_at: 1.minute.from_now)
    sign_in_browser(@lea.steam_id)
    visit duel_path(token: duel.token, locale: :en)

    find(".duel-shoot__seum", text: /Seum \+20/i).click
    shooter = find(".duel-side--mine .duel-card[data-side=mine]", match: :first)
    target = find(".duel-side--theirs .duel-card[data-front=true]", match: :first)
    page.driver.browser.action.click_and_hold(shooter.native).move_to(target.native).perform
    assert_selector ".duel-preview__chance--seum", text: /\d+%/
    page.driver.browser.action.release.perform

    eventually("the seum is spent") { duel.shots.reload.last&.seum }
    assert_equal 0, Game::DuelSeum.find_by(player_id: @lea.id).notches
  end
end
