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

  test "the Duels screen offers DEFIER for each reachable friend and none for a friend with no page open" do
    sign_in(@lea)
    get duels_path(locale: :en)
    assert_select "#challenge-friend-sheet form[action='#{duel_challenges_path(locale: :en)}'] input[name=friend_token][value='#{@hugo.token}']"
    assert_select "#challenge-friend-sheet button", text: "CHALLENGE"

    @hugo.update_columns(reachable_until: 1.minute.ago)
    get duels_path(locale: :en)
    assert_select "#challenge-friend-sheet button", text: "CHALLENGE", count: 0
    assert_select "#challenge-friend-sheet .duel-sheet__reason"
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
    assert_select "#challenge-friend-sheet details input[name='give[#{view[mine.id].id}--s#{view[mine.id].season_number}]']"

    post duel_challenges_path(locale: :en), params: { friend_token: @hugo.token, give: { "#{view[mine.id].id}--s#{view[mine.id].season_number}" => "2" },
      take: { "#{view[theirs.id].id}--s#{view[theirs.id].season_number}" => "1" } }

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
