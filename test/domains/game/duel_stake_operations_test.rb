require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"
require_relative "../../support/holdings"

# The stakes of a trade played as a duel: the receiver's side reserved at the proposal, the offer held by the trade, the pot paid once.
class Game::DuelStakeOperationsTest < ActiveSupport::TestCase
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
  end

  def proposed(offer: { @theirs => 1 }, request: { @mine => 2 }, from: @hugo, to: @lea)
    trade = Game::ProposeTrade.new.call(player: from, recipient: to, offer:, request:).value!
    Game::ChallengeFromTrade.new.call(player: to, trade_id: trade.id, days: 1)
  end

  def answer(operation, duel, player: @hugo) = operation.new.call(player:, token: duel.token, move_number: duel.reload.move_number)

  def started_duel(**terms) = answer(Game::AcceptChallenge, proposed(**terms).value!).value!

  def reserved(holding) = holding.reload.reserved

  def copies(player, card_season_id) = Game::Holding.where(player_id: player.id, card_season_id:).pick(:quantity, :reserved)

  def state_of_copies = [ copies(@lea, @mine), copies(@lea, @theirs), copies(@hugo, @mine), copies(@hugo, @theirs) ].map { it || [ 0, 0 ] }

  def settling_operation
    Class.new(Game::Operation) do
      include Game::DuelShooting

      def call(player:, duel:, seats:, winner:) = transaction { settle_stakes(duel, seats, winner) }
    end
  end

  def settle(duel, winner)
    settling_operation.new.call(player: @lea, duel:, seats: duel.seats.index_by { it.role.to_sym }, winner:)
  end

  test "a staked copy cannot be traded, only the free ones can" do
    proposed.value!
    other = accounts_players(:administrator)
    befriend(@lea, other)
    hold(other, @theirs, 1)

    result = Game::ProposeTrade.new.call(player: @lea, recipient: other, offer: { @mine => 2 }, request: { @theirs => 1 })
    assert_equal :insufficient_copies, result.failure
    assert_predicate Game::ProposeTrade.new.call(player: @lea, recipient: other, offer: { @mine => 1 }, request: { @theirs => 1 }), :success?
  end

  test "a copy already staked in another trade duel cannot be staked again" do
    other = accounts_players(:administrator)
    befriend(@lea, other)
    hold(other, @theirs, 1)
    second = Game::ProposeTrade.new.call(player: other, recipient: @lea, offer: { @theirs => 1 }, request: { @mine => 2 }).value!
    proposed.value!

    assert_equal Dry::Monads::Failure(:insufficient_copies), Game::ChallengeFromTrade.new.call(player: @lea, trade_id: second.id, days: 1)
    assert_equal 2, reserved(@lea_holding)
  end

  test "a proposal lapsed by the friend's removal frees the receiver's copies" do
    proposed.value!

    Game::LoseByRemoval.new.call(player: @hugo)

    assert_equal 0, reserved(@lea_holding)
  end

  test "releasing twice changes nothing and leaves the offer to the open trade" do
    duel = proposed.value!
    2.times { assert_predicate Game::ReleaseStakes.new.call(player: @lea, duel:), :success? }

    assert_equal [ 0, 1 ], [ reserved(@lea_holding), reserved(@hugo_holding) ]
    assert_empty Game::DuelStake.reserved
  end

  test "a staked copy is counted at stake, not in a trade" do
    proposed.value!

    reserved = Game::ReservedCopies.call(@lea, card_ids: [ catalog_card_seasons(:portal_one).card_id ])

    assert_equal [ 0, 2, 0 ], reserved.values.sole.to_h.values
  end

  test "the winner of a staked duel takes the loser's side and frees their own" do
    duel = started_duel
    total = Game::Holding.sum(:quantity)

    Game::LoseByRemoval.new.call(player: @hugo)

    assert_equal "challenger", duel.reload.result
    assert_equal [ [ 3, 0 ], [ 1, 0 ], [ 0, 0 ], [ 1, 0 ] ], state_of_copies
    assert_equal total, Game::Holding.sum(:quantity)
    assert_empty Game::DuelStake.reserved
  end

  test "the loser of a staked duel gives the winner the pot" do
    started_duel

    Game::LoseByRemoval.new.call(player: @lea)

    assert_equal [ [ 1, 0 ], [ 0, 0 ], [ 2, 0 ], [ 2, 0 ] ], state_of_copies
  end

  test "a draw returns the receiver's stake, leaves the offer to the reopened trade, and settling again changes nothing" do
    duel = started_duel

    2.times { assert_predicate settle(duel, :draw), :success? }

    assert_equal [ [ 3, 0 ], [ 0, 0 ], [ 0, 0 ], [ 2, 1 ] ], state_of_copies
  end

  test "settling twice after a win pays once" do
    duel = started_duel

    2.times { assert_predicate settle(duel, :challenger), :success? }

    assert_equal [ [ 3, 0 ], [ 1, 0 ], [ 0, 0 ], [ 1, 0 ] ], state_of_copies
  end

  test "a loser's short holding pays nothing, frees the reservation and creates no card" do
    duel = started_duel(offer: { @theirs => 2 })
    @hugo_holding.update_columns(quantity: 1, reserved: 1)

    assert_predicate settle(duel, :challenger), :success?

    assert_equal [ [ 3, 0 ], [ 0, 0 ], [ 0, 0 ], [ 1, 0 ] ], state_of_copies
  end

  test "a loser's missing holding pays nothing and does not block the end" do
    duel = started_duel
    @hugo_holding.destroy!

    assert_predicate settle(duel, :challenger), :success?

    assert_equal [ [ 3, 0 ], [ 0, 0 ], [ 0, 0 ], [ 0, 0 ] ], state_of_copies
    assert_empty Game::DuelStake.reserved
  end

  test "a loser's copies reserved elsewhere stay reserved after the pot moves" do
    duel = started_duel
    @hugo_holding.update_columns(quantity: 3, reserved: 2)

    assert_predicate settle(duel, :challenger), :success?

    assert_equal [ [ 2, 1 ], 1 ], [ copies(@hugo, @theirs), copies(@lea, @theirs).first ]
  end

  test "a pot whose winner has no seat player frees the loser's side" do
    duel = started_duel
    duel.seats.find_by!(role: "challenger").update!(player_id: nil, status: "left")

    assert_predicate settle(duel, :challenger), :success?

    assert_equal [ 2, 0 ], copies(@hugo, @theirs)
    assert_empty Game::DuelStake.reserved
  end

  test "unfriending ends a proposed duel and its trade and releases both sides" do
    proposal = proposed.value!

    Game::RemoveFriend.new.call(player: @hugo, friend: @lea).value!

    assert_equal [ "lapsed", 0, 0 ], [ proposal.reload.state, reserved(@lea_holding), reserved(@hugo_holding) ]
    assert_empty Game::DuelStake.reserved
  end

  test "unfriending leaves a started staked duel on" do
    duel = started_duel

    Game::RemoveFriend.new.call(player: @hugo, friend: @lea).value!

    assert_equal [ "active", 2, 1 ], [ duel.reload.state, reserved(@lea_holding), reserved(@hugo_holding) ]
  end

  test "going private ends the player's proposed duels once" do
    duel = proposed.value!
    event = Struct.new(:data).new({ player_id: @hugo.id, visibility: "private" })

    2.times { Game::Handlers::VisibilityChanged.call(event) }

    assert_equal [ "lapsed", 0 ], [ duel.reload.state, reserved(@lea_holding) ]
  end

  test "deleting a staked loser mid-duel gives the pot to the winner and deletes their stakes" do
    duel = started_duel
    @lea.update!(deleted_at: Time.current, steam_id: nil)

    Game::ReleasePlayer.new.call(player: @lea).value!

    assert_equal [ "removed", "opponent" ], [ duel.reload.ending, duel.result ]
    assert_equal %w[opponent], Game::DuelStake.where(duel_id: duel.id).pluck(:side)
    assert_equal [ [ 0, 0 ], [ 0, 0 ], [ 2, 0 ], [ 2, 0 ] ], state_of_copies
  end
end
