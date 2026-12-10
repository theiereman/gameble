require "application_system_test_case"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../../app/domains/game/test/support/lanes_duels"

class LanesTradeDuelTest < ApplicationSystemTestCase
  include SteamSignIn
  include LanesDuels
  include Holdings

  setup do
    befriended_with_decks
    go_offline(@lea)
    @hugo.update!(persona_name: "Hugo")
    mine = catalog_card_seasons(:portal_one).id
    theirs = catalog_card_seasons(:rare_card_one).id
    hold(@lea, mine, 3)
    hold(@hugo, theirs, 2)
    @trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { theirs => 1 }, request: { mine => 2 }).value!
    challenge = Game::ChallengeFromTrade.new.call(player: @lea, trade_id: @trade.id, days: 2).value!
    duel = Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.move_number).value!
    play_lanes_turn(duel, challenger: [ [ next_hand_card(duel.token, :challenger), 1 ] ])
  end

  test "the trade's screen reads the duel's turn and scores" do
    scores = Game::DuelByToken.call(deferred_duel_sent.token).then { [ it.challenger_score, it.opponent_score ] }

    sign_in_browser(@lea.steam_id)
    visit trade_path(token: @trade.token, locale: :fr)

    assert_selector ".trade-duel__turn", text: "Tour 2 : à vous de jouer"
    assert_selector ".trade-duel__lives", text: "Points : vous #{scores.first}, Hugo #{scores.last}"
  end
end
