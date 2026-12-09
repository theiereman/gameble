require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"
require_relative "../../support/holdings"

# A received trade proposal played as a deferred duel: proposed by the receiver, accepted or refused by the proposer, settled at its end.
class Game::TradeDuelTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include ShootingDuels
  include Holdings

  setup do
    travel_to Time.zone.now.change(usec: 0)
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea, values: Array.new(8) { |index| [ index + 3, 2 ] })
    shooting_deck(@hugo)
    befriend(@lea, @hugo)
    @mine = catalog_card_seasons(:portal_one).id
    @theirs = catalog_card_seasons(:rare_card_one).id
    @lea_holding = hold(@lea, @mine, 3)
    @hugo_holding = hold(@hugo, @theirs, 2)
    @trade = propose
  end

  def propose = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { @theirs => 1 }, request: { @mine => 2 }).value!

  def challenge(trade = @trade, player: @lea, days: 1) = Game::ChallengeFromTrade.new.call(player:, trade_id: trade.id, days:)

  def answer(operation, duel, player: @hugo) = operation.new.call(player:, token: duel.token, move_number: duel.reload.move_number)

  def reserved = [ @lea_holding, @hugo_holding ].map { it.reload.reserved }

  def started_duel = answer(Game::AcceptChallenge, challenge.value!).value!

  def settling_operation
    Class.new(Game::Operation) do
      include Game::DuelShooting

      def call(player:, duel:, seats:, winner:) = transaction { settle_stakes(duel, seats, winner) }
    end
  end

  def settle(duel, winner)
    settling_operation.new.call(player: @lea, duel:, seats: duel.seats.index_by { it.role.to_sym }, winner:)
  end

  test "the receiver's request is the challenger's stake and the offer the friend's, kept reserved by the trade" do
    duel = challenge.value!

    assert_equal [ @trade.id, @trade.revision, "challenged", "deferred", 1 ], [ duel.trade_id, duel.trade_revision, duel.state, duel.mode, duel.shot_days ]
    assert_equal [ [ "challenger", @mine, 2, true ], [ "opponent", @theirs, 1, false ] ],
      Game::DuelStake.where(duel_id: duel.id).order(:side).map { [ it.side, it.card_season_id, it.quantity, it.reserved_at.present? ] }
    assert_equal [ 2, 1 ], reserved
  end

  test "a private player or a non-friend cannot challenge from a trade, nor accept one" do
    @lea.update_columns(visibility: Accounts::Player.visibilities[:private])
    assert_equal Dry::Monads::Failure(:own_duels_closed), challenge

    @lea.update_columns(visibility: Accounts::Player.visibilities[:friends_only])
    Game::Friendship.delete_all
    assert_equal Dry::Monads::Failure(:not_a_friend), challenge
    assert_equal 0, Game::Duel.count

    befriend(@lea, @hugo)
    duel = challenge.value!
    Game::Friendship.delete_all
    assert_equal Dry::Monads::Failure(:not_a_friend), answer(Game::AcceptChallenge, duel)
    @hugo.update_columns(visibility: Accounts::Player.visibilities[:private])
    befriend(@lea, @hugo)
    assert_equal Dry::Monads::Failure(:own_duels_closed), answer(Game::AcceptChallenge, duel)
  end

  test "a trade duel is always deferred, at a time per shot the clock allows" do
    [ nil, 0, 4 ].each { assert_equal Dry::Monads::Failure(:invalid_days), challenge(days: it) }

    assert_equal 0, Game::Duel.count
  end

  test "only the receiver of an open proposal with both sides filled can challenge, and only once at a time" do
    assert_equal Dry::Monads::Failure(:not_allowed), challenge(player: @hugo)
    challenge.value!
    assert_equal Dry::Monads::Failure(:in_duel), challenge

    open = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: {}, request: { @mine => 1 }).value!
    assert_equal Dry::Monads::Failure(:open_request), challenge(open)
  end

  test "a tied pair cannot play it" do
    low, high = [ @lea.id, @hugo.id ].minmax
    Game::Market::TiedAccount.create!(low_account_id: low, high_account_id: high, signal: "one_way_trades", facts: {}, refreshed_at: Time.current)

    assert_equal Dry::Monads::Failure(:stake_unavailable), challenge
  end

  test "the trade cannot be accepted or countered while the proposal is open" do
    challenge.value!

    assert_equal Dry::Monads::Failure(:in_duel), Game::AcceptTrade.new.call(player: @lea, trade_id: @trade.id, revision: @trade.revision)
    assert_equal Dry::Monads::Failure(:in_duel),
      Game::CounterTrade.new.call(player: @lea, trade_id: @trade.id, revision: @trade.revision, offer: { @mine => 1 }, request: { @theirs => 1 })
    assert_equal [ 2, 1 ], reserved
  end

  test "accepting starts the deferred duel at once, moves the offer's reservation to the stake and locks the trade" do
    duel = started_duel

    assert_equal [ "active", "duelled", nil, [ 2, 1 ] ], [ duel.state, @trade.reload.status, @trade.closed_at, reserved ]
    assert_equal [ 1, 1 ], [ Game::DuelStake.reserved.where(duel_id: duel.id, side: "opponent").count, Game::DuelStake.reserved.where(duel_id: duel.id, side: "challenger").count ]
    assert_equal Dry::Monads::Failure(:trade_not_open), Game::AcceptTrade.new.call(player: @lea, trade_id: @trade.id, revision: @trade.revision)
    assert_equal Dry::Monads::Failure(:trade_not_open), Game::CancelTrade.new.call(player: @hugo, trade_id: @trade.id)
  end

  test "an accept refused when the trade is no longer open at its proposal changes nothing" do
    duel = challenge.value!
    @trade.update_columns(expires_at: 1.minute.ago)

    assert_equal Dry::Monads::Failure(:trade_changed), answer(Game::AcceptChallenge, duel)
    assert_equal [ "challenged", 0, "open" ], [ duel.reload.state, duel.move_number, @trade.reload.status ]
  end

  test "refusing the duel hands the trade back at its terms, free to be played again" do
    duel = challenge.value!

    answer(Game::RefuseChallenge, duel).value!

    assert_equal [ "cancelled", "open", [ 0, 1 ] ], [ duel.reload.state, @trade.reload.status, reserved ]
    assert_predicate challenge, :success?
  end

  test "the receiver withdraws the proposal and the trade is theirs to answer again" do
    duel = challenge.value!

    assert_equal Dry::Monads::Failure(:not_your_move), answer(Game::CancelChallenge, duel)
    answer(Game::CancelChallenge, duel, player: @lea).value!

    assert_equal [ "cancelled", "open", [ 0, 1 ] ], [ duel.reload.state, @trade.reload.status, reserved ]
    assert_predicate Game::AcceptTrade.new.call(player: @lea, trade_id: @trade.id, revision: @trade.revision), :success?
  end

  test "a proposal left unanswered lapses and leaves the trade open at its terms" do
    duel = challenge.value!
    travel Game::DuelClock::DEFERRED_START + 3.seconds

    Game::DuelDeadlineJob.perform_now(duel.token, duel.move_number)

    assert_equal [ "lapsed", "open", [ 0, 1 ] ], [ duel.reload.state, @trade.reload.status, reserved ]
  end

  test "cancelling, declining or expiring the trade ends the proposal and frees everything" do
    [ [ Game::CancelTrade, @hugo, "cancelled" ], [ Game::DeclineTrade, @lea, "declined" ] ].each do |operation, player, status|
      trade = @trade
      duel = challenge.value!
      assert_predicate operation.new.call(player:, trade_id: trade.id, revision: trade.revision), :success?
      assert_equal [ "cancelled", status, [ 0, 0 ], 0 ], [ duel.reload.state, trade.reload.status, reserved, Game::DuelStake.reserved.count ]
      @trade = propose
    end

    duel = challenge.value!
    travel 8.days
    assert_predicate Game::ExpireTrade.new.call(player: @hugo, trade_id: @trade.id), :success?
    assert_equal [ "cancelled", "expired", [ 0, 0 ] ], [ duel.reload.state, @trade.reload.status, reserved ]
  end

  test "hiding a profile cancels the trade and its proposal" do
    duel = challenge.value!

    Game::CancelOpenTrades.new.call(player: @hugo).value!

    assert_equal [ "cancelled", "cancelled", [ 0, 0 ] ], [ duel.reload.state, @trade.reload.status, reserved ]
  end

  test "the winner takes both sides and the trade closes as duelled, without a trade receipt" do
    duel = started_duel
    total = Game::Holding.sum(:quantity)

    Game::LoseByRemoval.new.call(player: @hugo)

    assert_equal [ "challenger", "duelled", total, [ 0, 0 ], 0 ], [ duel.reload.result, @trade.reload.status, Game::Holding.sum(:quantity), reserved, Game::DuelStake.reserved.count ]
    assert_predicate @trade.closed_at, :present?
    assert_equal [ 3, 1 ], [ @lea_holding.reload.quantity, Game::Holding.find_by!(player_id: @lea.id, card_season_id: @theirs).quantity ]
  end

  test "a draw calls the bet off and reopens the trade for the receiver, who cannot play it again" do
    duel = started_duel

    2.times { assert_predicate settle(duel, :draw), :success? }

    assert_equal [ "open", nil, Time.current + Game::Trade::LIFETIME, [ 0, 1 ] ], [ @trade.reload.status, @trade.closed_at, @trade.expires_at, reserved ]
    assert_empty Game::DuelStake.reserved
    assert_equal Dry::Monads::Failure(:duel_played), challenge
    assert_predicate Game::AcceptTrade.new.call(player: @lea, trade_id: @trade.id, revision: @trade.revision), :success?
  end

  test "each side reads the trade by where its duel stands, and the waiting count follows whose answer it is" do
    rows = -> { [ @lea, @hugo ].map { Game::TradesOf.find(it, @trade.token) } }
    assert_equal [ :yours, :theirs ], rows.call.map(&:state)
    assert_predicate rows.call.first, :duel_proposable?

    duel = challenge.value!
    assert_equal [ :duel_sent, :duel_received ], rows.call.map(&:state)
    assert_equal [ 0, 1 ], [ Game::TradesWaiting.call(@lea), Game::TradesWaiting.call(@hugo) ]

    answer(Game::AcceptChallenge, duel).value!
    assert_equal [ :in_duel, :in_duel ], rows.call.map(&:state)
    assert_equal [ duel.token, duel.token ], rows.call.map { it.duel.token }

    settle(duel, :challenger).value!
    duel.update_columns(state: "finished", result: "challenger", ending: "life", ended_at: Time.current)
    lea_row = Game::TradesOf.find(@lea, @trade.token)
    assert_equal [ :duelled, "won", :won ], [ lea_row.state, lea_row.outcome, lea_row.duel.outcome ]
    assert_includes Game::TradesOf.call(@lea).recent.map(&:token), @trade.token
  end

  test "a draw between players who are no longer friends cancels the trade and frees both sides" do
    duel = started_duel
    Game::RemoveFriend.new.call(player: @hugo, friend: @lea).value!

    assert_predicate settle(duel, :draw), :success?

    assert_equal [ "cancelled", [ 0, 0 ] ], [ @trade.reload.status, reserved ]
    assert_predicate @trade.closed_at, :present?
  end
end
