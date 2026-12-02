require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"
require_relative "../../support/holdings"

# A received trade proposal played as a duel: the trade stays locked while the challenge is open and closes at the launch.
class Game::DoubleOrNothingTest < ActiveSupport::TestCase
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
    @trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { @theirs => 1 }, request: { @mine => 2 }).value!
  end

  def challenge(trade = @trade, player: @lea) = Game::ChallengeFromTrade.new.call(player:, trade_id: trade.id)

  def answer(operation, duel, player: @hugo) = operation.new.call(player:, token: duel.token, move_number: duel.reload.move_number)

  def reserved = [ @lea_holding, @hugo_holding ].map { it.reload.reserved }

  def accepted_duel = answer(Game::AcceptChallenge, challenge.value!).value!

  test "the receiver's request is the challenger's stake and the offer the friend's, kept reserved by the trade" do
    duel = challenge.value!

    assert_equal [ @trade.id, @trade.revision, "challenged" ], [ duel.trade_id, duel.trade_revision, duel.state ]
    assert_equal [ [ "challenger", @mine, 2, true ], [ "opponent", @theirs, 1, false ] ],
      Game::DuelStake.where(duel_id: duel.id).order(:side).map { [ it.side, it.card_season_id, it.quantity, it.reserved_at.present? ] }
    assert_equal [ 2, 1 ], reserved
  end

  test "only the receiver of an open proposal with both sides filled can challenge, and only once" do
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

  test "the trade cannot be accepted or countered while the challenge is open, a refusal included" do
    duel = challenge.value!
    answer(Game::RefuseChallenge, duel).value!

    assert_equal Dry::Monads::Failure(:in_duel), Game::AcceptTrade.new.call(player: @lea, trade_id: @trade.id, revision: @trade.revision)
    assert_equal Dry::Monads::Failure(:in_duel), Game::CounterTrade.new.call(player: @lea, trade_id: @trade.id, revision: @trade.revision, offer: { @mine => 1 }, request: { @theirs => 1 })
    assert_equal [ 2, 1 ], reserved
  end

  test "accepting moves the offer's reservation to the stake without reserving it twice" do
    duel = accepted_duel

    assert_equal [ "accepted", [ 2, 1 ] ], [ duel.state, reserved ]
    assert_equal [ 1, 1 ], [ Game::DuelStake.reserved.where(duel_id: duel.id, side: "opponent").count, Game::DuelStake.reserved.where(duel_id: duel.id, side: "challenger").count ]
  end

  test "an accept refused when the trade is no longer open at its proposal changes nothing" do
    duel = challenge.value!
    @trade.update_columns(proposed_at: 1.minute.from_now)

    assert_equal Dry::Monads::Failure(:trade_changed), answer(Game::AcceptChallenge, duel)
    assert_equal [ "challenged", 0 ], [ duel.reload.state, duel.move_number ]
  end

  test "a withdrawal or a lapse after the accept leaves the trade open and reserved at its terms" do
    withdrawn = accepted_duel
    answer(Game::WithdrawChallenge, withdrawn, player: @lea).value!
    assert_equal [ "cancelled", "open", [ 0, 1 ], 0 ], [ withdrawn.reload.state, @trade.reload.status, reserved, Game::DuelStake.reserved.count ]

    lapsed = accepted_duel
    travel 63.seconds
    Game::DuelDeadlineJob.perform_now(lapsed.token, lapsed.move_number)
    assert_equal [ "lapsed", "open", [ 0, 1 ] ], [ lapsed.reload.state, @trade.reload.status, reserved ]
    assert_predicate Game::AcceptTrade.new.call(player: @lea, trade_id: @trade.id, revision: @trade.revision), :success?
  end

  test "a refusal then the lapse leaves the trade open at its terms" do
    duel = challenge.value!
    answer(Game::RefuseChallenge, duel).value!
    travel 63.seconds
    Game::DuelDeadlineJob.perform_now(duel.token, duel.move_number)

    assert_equal [ "lapsed", "open", [ 0, 1 ] ], [ duel.reload.state, @trade.reload.status, reserved ]
  end

  test "cancelling, declining or expiring the trade ends the challenge and frees everything" do
    [ [ Game::CancelTrade, @hugo, "cancelled" ], [ Game::DeclineTrade, @lea, "declined" ] ].each do |operation, player, status|
      trade = @trade
      duel = accepted_duel
      assert_predicate operation.new.call(player:, trade_id: trade.id, revision: trade.revision), :success?
      assert_equal [ "cancelled", status, [ 0, 0 ], 0 ], [ duel.reload.state, trade.reload.status, reserved, Game::DuelStake.reserved.count ]
      @trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { @theirs => 1 }, request: { @mine => 2 }).value!
    end

    duel = challenge.value!
    travel 8.days
    assert_predicate Game::ExpireTrade.new.call(player: @hugo, trade_id: @trade.id), :success?
    assert_equal [ "cancelled", "expired", [ 0, 0 ] ], [ duel.reload.state, @trade.reload.status, reserved ]
  end

  test "hiding a profile cancels the trade and its challenge" do
    duel = accepted_duel

    Game::CancelOpenTrades.new.call(player: @hugo).value!

    assert_equal [ "cancelled", "cancelled", [ 0, 0 ] ], [ duel.reload.state, @trade.reload.status, reserved ]
  end

  test "the launch closes the trade as duelled and the pot settles once, without a trade receipt" do
    duel = answer(Game::LaunchDuel, accepted_duel, player: @lea).value!

    assert_equal [ "active", "duelled", [ 2, 1 ] ], [ duel.state, @trade.reload.status, reserved ]
    assert_equal Dry::Monads::Failure(:trade_not_open), Game::AcceptTrade.new.call(player: @lea, trade_id: @trade.id, revision: @trade.revision)
    total = Game::Holding.sum(:quantity)

    Game::LoseByRemoval.new.call(player: @hugo)

    assert_equal [ "challenger", total, [ 0, 0 ], 0 ], [ duel.reload.result, Game::Holding.sum(:quantity), reserved, Game::DuelStake.reserved.count ]
    assert_equal [ 3, 1 ], [ @lea_holding.reload.quantity, Game::Holding.find_by!(player_id: @lea.id, card_season_id: @theirs).quantity ]
  end
end
