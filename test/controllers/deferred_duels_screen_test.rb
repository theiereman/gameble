require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"
require_relative "../support/shooting_duels"

# A deferred duel on the Duels screen: listed under DEFERRED and YOUR MOVE, answered and opened from the page, the
# friend's unseen shots played out before the board, and the tab count falling once they are seen.
class DeferredDuelsScreenTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LiveDuels
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea, name: "Lea deck")
    shooting_deck(@hugo, name: "Hugo deck")
    befriend_online(@lea, @hugo)
    Accounts::Presence.where(player_id: @hugo.id).delete_all
  end

  def challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 2).value!

  def accepted
    duel = challenge
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number, first: :challenger).value!
  end

  test "the challenged friend finds the challenge in YOUR MOVE and accepts it from the duel page" do
    duel = challenge
    sign_in(@hugo)

    get duels_path(locale: :en)
    assert_select "#duel-to-play-heading", "YOUR MOVE · 1"
    assert_select "a[href=?]", duel_path(locale: :en, token: duel.token)

    get duel_path(locale: :en, token: duel.token)
    assert_select "form[action=?]", accept_duel_challenge_path(locale: :en, token: duel.token)
    post accept_duel_challenge_path(locale: :en, token: duel.token), params: { move_number: duel.move_number }
    assert_equal "active", duel.reload.state
  end

  test "the challenger finds a running deferred duel under DEFERRED while the friend shoots" do
    duel = accepted
    sign_in(@lea)

    get duels_path(locale: :en)
    assert_select "#duel-to-play-heading", "YOUR MOVE · 1"
    shoot(@lea, duel, card: 0, target: 0)

    get duels_path(locale: :en)
    assert_select "#duel-deferred-heading", "DEFERRED · 1"
    assert_select "#duel-to-play-heading", false
  end

  test "opening the duel plays out the friend's shots first, then the count falls to zero" do
    duel = accepted
    first_option_lea = Game::DuelView.for(duel.reload, seat_of(duel, :challenger)).options.first
    shoot(@lea, duel, card: first_option_lea.card, target: first_option_lea.target)
    first_option = Game::DuelView.for(duel.reload, seat_of(duel, :opponent)).options.first
    shoot(@hugo, duel, card: first_option.card, target: first_option.target)
    sign_in(@lea)

    assert_equal 1, DuelsAgenda.new(@lea).deferred_to_play.size
    get duel_path(locale: :en, token: duel.token)
    assert_select "#duel-replay-heading", "WHILE YOU WERE AWAY"
    assert_select "#duel-board", false

    post duel_seen_path(locale: :en, token: duel.token)
    get duel_path(locale: :en, token: duel.token)
    assert_select "#duel-board"
    assert_select "#duel-replay-heading", false
  end

  test "a deferred duel that has ended still opens, without a time left to play" do
    duel = accepted
    first_option_lea = Game::DuelView.for(duel.reload, seat_of(duel, :challenger)).options.first
    shoot(@lea, duel, card: first_option_lea.card, target: first_option_lea.target)
    first_option = Game::DuelView.for(duel.reload, seat_of(duel, :opponent)).options.first
    shoot(@hugo, duel, card: first_option.card, target: first_option.target)
    duel.update_columns(state: "finished", ending: "life", result: "opponent", ended_at: Time.current, move_deadline_at: nil)
    sign_in(@lea)

    get duel_path(locale: :en, token: duel.token)
    assert_response :success
    assert_select "#duel-replay-heading"
    assert_select ".duel-table__tag", "DEFERRED"
    assert_select ".duel-table__note", false

    post duel_seen_path(locale: :en, token: duel.token)
    get duel_path(locale: :en, token: duel.token)
    assert_response :success
    assert_select ".duel-table__note", false
  end
end
