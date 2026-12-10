require "test_helper"
require "support/holdings"
require_relative "support/lanes_duels"

class Game::LanesTradeDuelTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels
  include Holdings

  setup do
    travel_to Time.zone.now.change(usec: 0)
    befriended_with_decks
    go_offline(@lea)
    @mine = catalog_card_seasons(:portal_one).id
    @theirs = catalog_card_seasons(:rare_card_one).id
    hold(@lea, @mine, 3)
    hold(@hugo, @theirs, 2)
    @trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { @theirs => 1 }, request: { @mine => 2 }).value!
  end

  def challenge = Game::ChallengeFromTrade.new.call(player: @lea, trade_id: @trade.id, days: 1)

  def accept(duel) = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!

  def rigged(challenger:, opponent:)
    duel = accept(challenge.value!)
    { challenger:, opponent: }.each do |role, (attack, defence)|
      duel[:"#{role}_cards"] = duel.snapshot(role).map { it.merge(attack:, defence:) }
      duel[:"#{role}_draw_order"] = (0...8).to_a
    end
    duel.save!
    duel
  end

  def place(player, duel, turn)
    cards = [ { card: turn - 1, lane: turn.clamp(1, 3) } ]
    Game::PlaceCards.new.call(player:, token: duel.token, turn:, cards:).value!
  end

  def play_out(duel)
    1.upto(4) { |turn| [ @lea, @hugo ].each { place(it, duel, turn) } }
    duel.reload
  end

  def lapse
    travel 48.hours + Game::DuelClock::JOB_DELAY
    sweep_duel_deadlines
  end

  def shown(player = @lea) = Game::TradeDuels.for(player, [ @trade ])[@trade.id]

  def assert_settled(status:, lea:, hugo:, closed: true)
    @trade.reload
    assert_equal [ status, closed ], [ @trade.status, @trade.closed_at.present? ]
    assert_equal [ lea, hugo ], [ @lea, @hugo ].map { |player| [ @mine, @theirs ].map { copies_and_reserved(player, it) } }
    assert_empty Game::DuelStake.reserved
  end

  def copies_and_reserved(player, card_season_id)
    Game::Holding.where(player_id: player.id, card_season_id:).pick(:quantity, :reserved) || [ 0, 0 ]
  end

  def assert_reopened
    assert_settled(status: "open", closed: false, lea: [ [ 3, 0 ], [ 0, 0 ] ], hugo: [ [ 0, 0 ], [ 2, 1 ] ])
  end

  test "a win takes both sides" do
    duel = play_out(rigged(challenger: [ 10, 3 ], opponent: [ 1, 1 ]))

    assert_equal [ "finished", "challenger" ], [ duel.state, duel.result ]
    assert_settled(status: "duelled", lea: [ [ 3, 0 ], [ 1, 0 ] ], hugo: [ [ 0, 0 ], [ 1, 0 ] ])
  end

  test "a loss gives the staked copies away" do
    duel = play_out(rigged(challenger: [ 1, 1 ], opponent: [ 10, 3 ]))

    assert_equal [ "finished", "opponent" ], [ duel.state, duel.result ]
    assert_settled(status: "duelled", lea: [ [ 1, 0 ], [ 0, 0 ] ], hugo: [ [ 2, 0 ], [ 2, 0 ] ])
  end

  test "a draw reopens the trade" do
    duel = play_out(rigged(challenger: [ 3, 3 ], opponent: [ 3, 3 ]))

    assert_equal [ "finished", "draw" ], [ duel.state, duel.result ]
    assert_reopened
  end

  test "a lapse before the acceptance leaves the trade open, to be duelled again" do
    duel = challenge.value!
    lapse

    assert_equal "lapsed", duel.reload.state
    assert_reopened
    assert_nil shown
    assert_predicate challenge, :success?
  end

  test "a lapse after the acceptance reopens the trade, shown as a duel nobody played" do
    duel = accept(challenge.value!)
    lapse

    assert_equal [ "lapsed", nil ], [ duel.reload.state, duel.result ]
    assert_reopened
    assert_equal 7.days.from_now, @trade.expires_at
    assert_equal [ duel.token, true, false, false ], [ shown.token, shown.unplayed?, shown.active?, shown.your_turn ]
    assert_equal Dry::Monads::Failure(:duel_played), challenge
  end

  test "a lapse after the acceptance cancels the trade of two players who are no longer friends" do
    accept(challenge.value!)
    Game::RemoveFriend.new.call(player: @lea, friend: @hugo).value!
    lapse

    assert_settled(status: "cancelled", lea: [ [ 3, 0 ], [ 0, 0 ] ], hugo: [ [ 0, 0 ], [ 2, 0 ] ])
  end

  test "the trade reads the turn, whose it is and the scores" do
    duel = rigged(challenger: [ 10, 3 ], opponent: [ 1, 1 ])
    assert_equal [ 1, true, 0, 0 ], [ shown.turn, shown.your_turn, shown.your_tally, shown.their_tally ]

    place(@lea, duel, 1)
    assert_equal [ false, true ], [ shown.your_turn, shown(@hugo).your_turn ]

    place(@hugo, duel, 1)
    mine, theirs = duel.reload.values_at(:challenger_score, :opponent_score)
    assert_operator mine, :>, 0
    assert_equal [ 2, mine, theirs ], [ shown.turn, shown.your_tally, shown.their_tally ]
    assert_equal [ theirs, mine ], [ shown(@hugo).your_tally, shown(@hugo).their_tally ]
  end
end
