require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"
require_relative "../support/shooting_duels"

# The Duels screen's friend sheet, the challenge dialog over any screen, the waiting page, and the four answers.
class DuelChallengesControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LiveDuels
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea, values: Array.new(8) { |index| [ index + 3, 2 ] }, name: "Lea secret deck")
    shooting_deck(@hugo)
    befriend(@lea, @hugo)
  end

  def challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!

  test "the sheet lists every friend who can duel, marks the reachable ones online and offers the player's complete decks" do
    sign_in(@lea)
    get duels_path(locale: :en)
    assert_select "#challenge-friend-sheet form[action='#{duel_challenges_path(locale: :en)}'] input[name=friend_token][value='#{@hugo.token}']"
    assert_select "#challenge-friend-sheet .duel-challenge__friend[data-reachable=true]", 1
    assert_select "#challenge-friend-sheet input[name=mode][value=live][checked]"
    assert_select "#challenge-friend-sheet input[name=days][value='1'][checked]"
    assert_select "#challenge-friend-sheet input[name=deck_token][checked]", 1
    assert_select "#challenge-friend-sheet button[type=submit]", text: "CHALLENGE"
    assert_select "#duel-online-heading", "Online · 1"

    @hugo.update_columns(reachable_until: 1.minute.ago)
    get duels_path(locale: :en)
    assert_select "#challenge-friend-sheet .duel-challenge__friend[data-reachable=false] input[value='#{@hugo.token}']"
    assert_select "#challenge-friend-sheet .duel-challenge__live-only"
    assert_select ".duel-online__note", "No friend online right now."
  end

  test "a live challenge ignores the days the sheet still sends, and a deferred one keeps them" do
    sign_in(@lea)

    post duel_challenges_path(locale: :en), params: { mode: "live", days: "2", friend_token: @hugo.token }
    assert_equal [ "live", nil ], Game::Duel.sole.then { [ it.mode, it.shot_days ] }

    Game::CancelChallenge.new.call(player: @lea, token: Game::Duel.sole.token, move_number: 0).value!
    post duel_challenges_path(locale: :en), params: { mode: "deferred", days: "2", friend_token: @hugo.token }
    assert_equal 2, Game::Duel.find_by!(mode: "deferred").shot_days
  end

  test "the challenge freezes the deck the player chose, not the latest one" do
    chosen = Game::Deck.find_by!(player_id: @lea.id, name: "Lea secret deck")
    shooting_deck(@lea, name: "Lea newer deck")
    sign_in(@lea)

    post duel_challenges_path(locale: :en), params: { mode: "live", friend_token: @hugo.token, deck_token: chosen.token }

    assert_equal chosen.token, Game::DuelSeat.find_by!(role: "challenger").deck_token
  end

  test "the stake fields of one friend load on their own, and only the chosen friend's stake counts" do
    view = Catalog::CardViews.call([ catalog_card_seasons(:portal_one).id ], locale: :en)
    Game::Holding.create!(player_id: @lea.id, card_season_id: catalog_card_seasons(:portal_one).id, quantity: 2)
    Game::Holding.create!(player_id: @hugo.id, card_season_id: catalog_card_seasons(:rare_card_one).id, quantity: 1)
    sign_in(@lea)

    get duel_stake_path(friend_token: @hugo.token, locale: :en)
    key = "#{view.values.first.id}--s#{view.values.first.season_number}"
    assert_select "turbo-frame#duel-stake-#{@hugo.token} input[name='stakes[#{@hugo.token}][give][#{key}]'][max='2']"

    post duel_challenges_path(locale: :en), params: { mode: "live", friend_token: @hugo.token, stakes: { "someone-else" => { give: { key => "2" } }, @hugo.token => { give: { key => "" } } } }
    assert_empty Game::Duel.sole.stakes
  end

  test "sending opens the waiting page with its cancel button" do
    sign_in(@lea)

    post duel_challenges_path(locale: :en), params: { friend_token: @hugo.token }

    duel = Game::Duel.sole
    assert_redirected_to duel_path(token: duel.token, locale: :en)
    follow_redirect!
    assert_select ".duel-sheet__waiting [role=status]", /Waiting for/
    assert_select "form[action='#{cancel_duel_challenge_path(token: duel.token, locale: :en)}'] input[name=move_number][value='0']"
  end

  test "a refused send goes back to the Duels screen with the reason" do
    sign_in(@lea)
    @hugo.update_columns(reachable_until: nil)

    post duel_challenges_path(locale: :en), params: { friend_token: @hugo.token }

    assert_redirected_to duels_path(locale: :en)
    assert_equal Game::ChallengeFriend.failure_message(:friend_unreachable), flash[:alert]
  end

  test "the friend sees the dialog over any screen with the challenger's cards by cost and nothing of the queue" do
    duel = challenge
    sign_in(@hugo)

    get friends_path(locale: :en)

    assert_select "#challenge-received dialog[open] .modal__title", "Challenge received"
    assert_select "#challenge-received .duel-challenge__card", 8
    assert_select "#challenge-received form[action='#{accept_duel_challenge_path(token: duel.token, locale: :en)}'] input[name=move_number][value='0']"
    assert_select "#challenge-received form[action='#{refuse_duel_challenge_path(token: duel.token, locale: :en)}']"
    stats = css_select(".duel-challenge__stats").map { it.text.scan(/\d+/).map(&:to_i).sum }
    assert_equal stats.sort, stats
    assert_not_includes response.body, "Lea secret deck"
    assert_not_includes response.body, duel.seats.find_by(role: "challenger").stream_key
    assert_no_match(/data-(?:duel|seat|card-season)-id/, response.body)
    assert_no_match(/\b#{duel.id}\b.{0,5}\b#{duel.seats.first.id}\b/, response.body)
  end

  test "the challenger sees no dialog and a player with nothing pending sees none" do
    challenge
    sign_in(@lea)
    get duels_path(locale: :en)
    assert_select "#challenge-received dialog", 0

    sign_in(accounts_players(:administrator))
    get duels_path(locale: :en)
    assert_select "#challenge-received dialog", 0
  end

  test "accepting opens the board for the friend, and the challenger's page then shows it too" do
    duel = challenge
    sign_in(@hugo)

    post accept_duel_challenge_path(token: duel.token, locale: :en), params: { move_number: 0 }

    assert_redirected_to duel_path(token: duel.token, locale: :en)
    follow_redirect!
    assert_select "#duel-board"
    sign_in(@lea)
    get duel_path(token: duel.token, locale: :en)
    assert_select "#duel-board"
  end

  test "a late accept is refused with the reason" do
    duel = challenge
    sign_in(@hugo)

    travel 61.seconds do
      post accept_duel_challenge_path(token: duel.token, locale: :en), params: { move_number: 0 }
    end

    assert_redirected_to duels_path(locale: :en)
    assert_equal Game::AcceptChallenge.failure_message(:challenge_over), flash[:alert]
  end

  test "refusing goes back where the friend was and the challenger's page is unchanged" do
    duel = challenge
    sign_in(@lea)
    get duel_path(token: duel.token, locale: :en)
    before = css_select(".duel-sheet__waiting").to_s
    sign_in(@hugo)

    post refuse_duel_challenge_path(token: duel.token, locale: :en), params: { move_number: 0 }, headers: { "HTTP_REFERER" => friends_url(locale: :en) }

    assert_redirected_to friends_url(locale: :en)
    get friends_path(locale: :en)
    assert_select "#challenge-received dialog", 0
    sign_in(@lea)
    get duel_path(token: duel.token, locale: :en)
    assert_equal before.gsub(/value="[^"]{20,}"/, ""), css_select(".duel-sheet__waiting").to_s.gsub(/value="[^"]{20,}"/, "")
  end

  test "cancelling closes the challenge and goes back to the Duels screen" do
    duel = challenge
    sign_in(@lea)

    post cancel_duel_challenge_path(token: duel.token, locale: :en), params: { move_number: 0 }

    assert_redirected_to duels_path(locale: :en)
    assert_equal "cancelled", duel.reload.state
  end

  test "a player with no seat, and the wrong seat, are refused every answer" do
    duel = challenge
    sign_in(accounts_players(:administrator))
    post accept_duel_challenge_path(token: duel.token, locale: :en), params: { move_number: 0 }
    assert_response :forbidden
    post refuse_duel_challenge_path(token: duel.token, locale: :en), params: { move_number: 0 }
    assert_response :forbidden
    post cancel_duel_challenge_path(token: duel.token, locale: :en), params: { move_number: 0 }
    assert_response :forbidden

    sign_in(@lea)
    post accept_duel_challenge_path(token: duel.token, locale: :en), params: { move_number: 0 }
    assert_response :forbidden
    sign_in(@hugo)
    post cancel_duel_challenge_path(token: duel.token, locale: :en), params: { move_number: 0 }
    assert_response :forbidden
    assert_equal "challenged", duel.reload.state
  end

  test "a staked send reserves the stake, and the friend's dialog shows both sides with rarity and price" do
    mine = catalog_card_seasons(:portal_one)
    theirs = catalog_card_seasons(:rare_card_one)
    Game::Holding.create!(player_id: @lea.id, card_season_id: mine.id, quantity: 2)
    Game::Holding.create!(player_id: @hugo.id, card_season_id: theirs.id, quantity: 1)
    view = Catalog::CardViews.call([ mine.id, theirs.id ], locale: :en)
    sign_in(@lea)

    get duels_path(locale: :en)
    assert_select "#challenge-friend-sheet details turbo-frame#duel-stake-#{@hugo.token}[loading=lazy][src='#{duel_stake_path(friend_token: @hugo.token, locale: :en)}']"

    post duel_challenges_path(locale: :en), params: { mode: "live", friend_token: @hugo.token, stakes: { @hugo.token => {
      give: { "#{view[mine.id].id}--s#{view[mine.id].season_number}" => "2" }, take: { "#{view[theirs.id].id}--s#{view[theirs.id].season_number}" => "1" } } } }

    assert_equal 2, Game::Holding.find_by(player_id: @lea.id, card_season_id: mine.id).reserved
    sign_in(@hugo)
    get friends_path(locale: :en)
    assert_select "#challenge-received .duel-stake__side", 2
    assert_select "#challenge-received .duel-stake__quantity", text: "×2"
  end

  test "a staked send with an empty side goes back with the reason and writes nothing" do
    sign_in(@lea)

    post duel_challenges_path(locale: :en), params: { friend_token: @hugo.token, give: { "none--s1" => "1" } }

    assert_redirected_to duels_path(locale: :en)
    assert_equal 0, Game::Duel.count
  end
end
