require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"

# The Duels screen's friend sheet, the challenge dialog over any screen, the waiting page, and the four answers.
class DuelChallengesControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LiveDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    deck_of(@lea, values: Array.new(8) { |index| [ index + 3, 2 ] }, name: "Lea secret deck")
    deck_of(@hugo, values: Array.new(8) { [ 5, 3 ] })
    befriend_online(@lea, @hugo)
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
    assert_select ".duel-friends .duel-window__note", "1"

    Accounts::Presence.where(player_id: @hugo.id).update_all(expires_at: 1.minute.ago)
    get duels_path(locale: :en)
    assert_select "#challenge-friend-sheet .duel-challenge__friend[data-reachable=false] input[value='#{@hugo.token}']"
    assert_select "#challenge-friend-sheet .duel-challenge__live-only"
    assert_select ".duel-friends .duel-window__line", "No friend online right now."
  end

  test "a friend's challenge button opens the sheet on them, live when they are online and deferred otherwise" do
    sign_in(@lea)
    get friends_path(locale: :en)
    assert_select ".friends__friend a[href=?][data-turbo-prefetch=false]", duels_path(friend: @hugo.token, locale: :en), "Challenge"

    { 1.hour.from_now => "live", 1.minute.ago => "deferred" }.each do |expires_at, mode|
      Accounts::Presence.where(player_id: @hugo.id).delete_all
      Presences.open(@hugo, expires_at:)
      get duels_path(friend: @hugo.token, locale: :en)
      assert_redirected_to duels_path(locale: :en)
      follow_redirect!
      assert_select "#challenge-friend-sheet[open]"
      assert_select "#challenge-friend-sheet input[name=friend_token][value='#{@hugo.token}'][checked]:not([disabled])"
      assert_select "#challenge-friend-sheet input[name=mode][value=#{mode}][checked]"
    end

    get duels_path(locale: :en)
    assert_select "#challenge-friend-sheet[open]", 0
  end

  test "a live challenge ignores the days the sheet still sends, and a deferred one keeps them" do
    sign_in(@lea)

    post duel_challenges_path(locale: :en), params: { mode: "live", days: "2", friend_token: @hugo.token }
    assert_equal [ "live", nil ], Game::Duel.sole.then { [ it.mode, it.turn_days ] }

    Game::CancelChallenge.new.call(player: @lea, token: Game::Duel.sole.token, move_number: 0).value!
    post duel_challenges_path(locale: :en), params: { mode: "deferred", days: "2", friend_token: @hugo.token }
    assert_equal 2, Game::Duel.find_by!(mode: "deferred").turn_days
  end

  test "the challenge freezes the deck the player chose, not the latest one" do
    chosen = Game::Deck.find_by!(player_id: @lea.id, name: "Lea secret deck")
    deck_of(@lea, name: "Lea newer deck")
    sign_in(@lea)

    post duel_challenges_path(locale: :en), params: { mode: "live", friend_token: @hugo.token, deck_token: chosen.token }

    assert_equal chosen.token, Game::DuelSeat.find_by!(role: "challenger").deck_token
  end

  test "sending reopens the Duels screen with the challenge waiting in its sheet, recalling the friend and the deck" do
    sign_in(@lea)
    freeze_time

    post duel_challenges_path(locale: :en), params: { mode: "live", friend_token: @hugo.token }

    duel = Game::Duel.sole
    assert_redirected_to duels_path(locale: :en)
    follow_redirect!
    assert_html_fixture "challenge_sheet_waiting", "#challenge-friend-sheet"
    assert_select "dialog#challenge-friend-sheet[open] turbo-frame#challenge-sent[data-url='#{duel_challenge_path(token: duel.token, locale: :en)}']"
    assert_select "#challenge-sent .duel-sent__deck", "Lea secret deck"
    assert_select "#challenge-sent [role=status]", /Waiting for/
    assert_select "#challenge-sent [data-countdown-total-value='60']"
    assert_select "#challenge-sent form[action='#{cancel_duel_challenge_path(token: duel.token, locale: :en)}'] input[name=move_number][value='0']"
    assert_select "#challenge-friend-sheet form.duel-challenge[hidden]"
  end

  test "a deferred challenge waits two days in the sheet, and a live one still pending reopens it on the next visit" do
    sign_in(@lea)

    post duel_challenges_path(locale: :en), params: { mode: "deferred", days: "2", friend_token: @hugo.token }
    follow_redirect!
    assert_select "#challenge-sent .duel-sent__time", "2 days"
    assert_select "#challenge-sent [data-countdown-total-value]", 0
    get duels_path(locale: :en)
    assert_select "dialog#challenge-friend-sheet[open]", 0

    post duel_challenges_path(locale: :en), params: { mode: "live", friend_token: @hugo.token }
    get duels_path(locale: :en)
    assert_select "dialog#challenge-friend-sheet[open] #challenge-sent [role=status]", /Waiting for/
  end

  test "the waiting frame follows the answer: accepted, then not accepted once refused and lapsed, and only for the challenger" do
    duel = challenge
    sign_in(@hugo)
    get duel_challenge_path(token: duel.token, locale: :en)
    assert_response :forbidden

    sign_in(@lea)
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: 0).value!
    get duel_challenge_path(token: duel.token, locale: :en)
    assert_select "turbo-frame#challenge-sent [role=status]", /accepted the challenge/
    assert_select "turbo-frame#challenge-sent a[href='#{duel_path(token: duel.token, locale: :en)}']", "Join the duel"

    refused = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 1).value!
    Game::RefuseChallenge.new.call(player: @hugo, token: refused.token, move_number: 0).value!
    get duel_challenge_path(token: refused.token, locale: :en)
    assert_select "turbo-frame#challenge-sent [role=status]", /Waiting for/
    refused.update_columns(state: "lapsed", ended_at: Time.current)
    get duel_challenge_path(token: refused.token, locale: :en)
    assert_select "turbo-frame#challenge-sent [role=status]", /did not answer in time/
    assert_select "turbo-frame#challenge-sent [data-action='click->challenge-sheet#again']"
    assert_html_fixture "challenge_sent_lapsed", "turbo-frame#challenge-sent"
  end

  test "a refused send goes back to the Duels screen with the reason" do
    sign_in(@lea)
    Accounts::Presence.where(player_id: @hugo.id).delete_all

    post duel_challenges_path(locale: :en), params: { friend_token: @hugo.token }

    assert_redirected_to duels_path(locale: :en)
    assert_equal Game::ChallengeFriend.failure_message(:friend_unreachable), flash[:alert]
  end

  test "the friend sees the dialog over any screen with the challenger's cards by cost and nothing of the queue" do
    duel = challenge
    sign_in(@hugo)

    get friends_path(locale: :en)

    assert_select "#challenge-received dialog[open] .duel-offer__title", "Challenge received"
    assert_select "#challenge-received .duel-challenge__card", 8
    assert_select "#challenge-received form#challenge-received-accept[action='#{accept_duel_challenge_path(token: duel.token, locale: :en)}'] input[name=move_number][value='0']"
    assert_select "#challenge-received-accept input[name=deck_token][checked]", 1
    assert_select "#challenge-received .duel-offer__answer button[type=submit][form=challenge-received-accept]", "Accept"
    assert_select "#challenge-received form[action='#{refuse_duel_challenge_path(token: duel.token, locale: :en)}']"
    stats = css_select(".duel-challenge__stats").map { it.text.scan(/\d+/).map(&:to_i).sum }
    assert_equal stats.sort, stats
    assert_not_includes response.body, "Lea secret deck"
    assert_not_includes response.body, duel.seats.find_by(role: "challenger").stream_key
    assert_no_match(/data-(?:duel|seat|card-season)-id/, response.body)
  end

  test "a deferred challenge received is answered on its page, under the challenger's cards" do
    duel = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 1).value!
    sign_in(@hugo)

    get duel_path(token: duel.token, locale: :en)

    assert_select ".duel-offer--page .duel-challenge__card", 8
    assert_select ".duel-offer--page .modal__info b", "2 days"
    assert_select ".duel-offer--page form[action='#{refuse_duel_challenge_path(token: duel.token, locale: :en)}'] .button--quiet"
    assert_not_includes response.body, "Lea secret deck"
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

  test "the challenged player's chosen deck is the one the duel freezes, not their latest" do
    chosen = Game::Deck.where(player_id: @hugo.id).sole
    travel 1.minute
    latest = Game::Deck.create!(player_id: @hugo.id, name: "Latest")
    Game::DeckCard.where(deck_id: chosen.id).order(:slot).each { Game::DeckCard.create!(deck: latest, slot: it.slot, card_season_id: it.card_season_id, card_id: it.card_id) }
    duel = challenge
    sign_in(@hugo)

    post accept_duel_challenge_path(token: duel.token, locale: :en), params: { move_number: 0, deck_token: chosen.token }

    assert_equal chosen.token, duel.reload.seats.find { it.role == "opponent" }.deck_token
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

  test "a deck over the budget is listed unavailable in both sheets and a challenge frozen with it is refused in words" do
    over = deck_of(@lea, values: Array.new(8) { [ 8, 4 ] }, name: "Lea dear deck")
    sign_in(@lea)

    get duels_path(locale: :en)
    assert_select "#challenge-friend-sheet input[name=deck_token][value='#{over.token}'][disabled]"
    assert_select "#challenge-friend-sheet .duel-challenge__deck-cost", text: "Deck over budget"

    post duel_challenges_path(locale: :en), params: { friend_token: @hugo.token, deck_token: over.token }
    assert_equal "This deck is over the budget of 85.", flash[:alert]
    assert_equal 0, Game::Duel.count

    duel = challenge
    give_duel_values(Game::DeckCard.where(deck_id: Game::Deck.find_by!(player_id: @hugo.id).id).select(:card_season_id), attack: 8, defence: 4)
    sign_in(@hugo)
    get duels_path(locale: :en)
    assert_select "input[name=deck_token][disabled]"
    assert_select ".duel-challenge__deck-cost", text: "Deck over budget"
    post accept_duel_challenge_path(token: duel.token, locale: :en), params: { move_number: 0 }
    assert_equal "This deck is over the budget of 85.", flash[:alert]
    assert_equal "challenged", duel.reload.state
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
end
