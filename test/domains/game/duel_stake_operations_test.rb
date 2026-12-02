require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"
require_relative "../../support/holdings"

# A stake on a challenge: the challenger's side reserved at sending, the friend's at accepting, released at every end.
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

  def stake(offer = { @mine => 2 }, request = { @theirs => 1 }) = { offer:, request: }

  def send_staked(stake = stake(), player: @lea, friend: @hugo)
    Game::ChallengeFriend.new.call(player:, friend_token: friend.token, stake:)
  end

  def answer(operation, duel, player: @hugo) = operation.new.call(player:, token: duel.token, move_number: duel.reload.move_number)

  def reserved(holding) = holding.reload.reserved

  def live_reservations(player)
    Game::DuelStake.reserved.joins(duel: :seats).where("game_duel_seats.role = game_duel_stakes.side AND game_duel_seats.player_id = ?", player.id)
      .group(:card_season_id).sum(:quantity)
  end

  test "sending a staked challenge keeps the rows and reserves the challenger's side only" do
    duel = send_staked.value!

    assert_equal "challenged", duel.state
    assert_equal [ [ "challenger", @mine, 2, true ], [ "opponent", @theirs, 1, false ] ],
      Game::DuelStake.where(duel_id: duel.id).order(:side).map { [ it.side, it.card_season_id, it.quantity, it.reserved_at.present? ] }
    assert_equal [ 2, 0 ], [ reserved(@lea_holding), reserved(@hugo_holding) ]
  end

  test "an invalid stake creates nothing" do
    [ [ {}, { @theirs => 1 } ], [ { @mine => 2 }, {} ], [ { @mine => 0 }, { @theirs => 1 } ], [ { @mine => 1 }, { @theirs => 3 } ],
      [ { @mine => 4 }, { @theirs => 1 } ], [ { @mine => 1 }, { catalog_card_seasons(:common_card_one).id => 1 } ],
      [ (1..5).to_h { [ it, 1 ] }, { @theirs => 1 } ] ].each do |offer, request|
      assert_predicate send_staked(stake(offer, request)), :failure?
    end

    assert_equal [ 0, 0, 0 ], [ Game::Duel.count, Game::DuelStake.count, reserved(@lea_holding) ]
  end

  test "a tied pair is refused with a code that names no tie" do
    low, high = [ @lea.id, @hugo.id ].minmax
    Game::Market::TiedAccount.create!(low_account_id: low, high_account_id: high, signal: "one_way_trades", facts: {}, refreshed_at: Time.current)

    assert_equal Dry::Monads::Failure(:stake_unavailable), send_staked
  end

  test "a staked copy cannot be traded, only the free ones can" do
    send_staked.value!
    other = accounts_players(:administrator)
    befriend(@lea, other)
    hold(other, @theirs, 1)

    result = Game::ProposeTrade.new.call(player: @lea, recipient: other, offer: { @mine => 2 }, request: { @theirs => 1 })
    assert_equal :insufficient_copies, result.failure
    assert_predicate Game::ProposeTrade.new.call(player: @lea, recipient: other, offer: { @mine => 1 }, request: { @theirs => 1 }), :success?
  end

  test "a copy already staked in another challenge cannot be staked again" do
    send_staked(stake({ @mine => 2 })).value!
    other = accounts_players(:administrator)
    befriend(@lea, other)
    hold(other, @theirs, 1)

    assert_predicate send_staked(stake({ @mine => 2 }, { @theirs => 1 }), friend: other), :failure?
    assert_equal 2, reserved(@lea_holding)
  end

  test "a staked challenge lapsed by the friend's removal frees the challenger's copies" do
    send_staked.value!

    Game::LoseByRemoval.new.call(player: @hugo)

    assert_equal 0, reserved(@lea_holding)
  end

  test "accepting a staked challenge reserves the friend's side and waits for the launch" do
    duel = send_staked.value!

    accepted = answer(Game::AcceptChallenge, duel).value!

    assert_equal [ "accepted", 1, 30.seconds.from_now ], [ accepted.state, accepted.move_number, accepted.move_deadline_at ]
    assert_equal [ 2, 1 ], [ reserved(@lea_holding), reserved(@hugo_holding) ]
    assert_equal 1, Rails.configuration.event_store.read.of_type([ Game::DuelStakeAccepted ]).count
  end

  test "an accept whose copies are gone changes nothing" do
    duel = send_staked.value!
    @hugo_holding.update_columns(reserved: 2)

    assert_equal Dry::Monads::Failure(:stake_unavailable), answer(Game::AcceptChallenge, duel)
    assert_equal [ "challenged", 0, 2 ], [ duel.reload.state, duel.move_number, reserved(@hugo_holding) ]
  end

  test "a cancel, a lapse and a refusal then lapse release every reserved copy once" do
    cancelled = send_staked.value!
    accepted = answer(Game::AcceptChallenge, cancelled).value!
    answer(Game::WithdrawChallenge, accepted, player: @lea).value!
    assert_equal [ 0, 0, "cancelled" ], [ reserved(@lea_holding), reserved(@hugo_holding), accepted.reload.state ]

    lapsed = send_staked.value!
    travel 63.seconds
    Game::DuelDeadlineJob.perform_now(lapsed.token, 0)
    assert_equal [ 0, "lapsed" ], [ reserved(@lea_holding), lapsed.reload.state ]

    refused = send_staked.value!
    answer(Game::RefuseChallenge, refused).value!
    assert_equal 2, reserved(@lea_holding)
    travel 63.seconds
    Game::DuelDeadlineJob.perform_now(refused.token, 0)
    assert_equal [ 0, "lapsed", {} ], [ reserved(@lea_holding), refused.reload.state, live_reservations(@lea) ]
  end

  test "an accepted staked challenge lapses and releases both sides" do
    duel = answer(Game::AcceptChallenge, send_staked.value!).value!
    travel 63.seconds

    Game::DuelDeadlineJob.perform_now(duel.token, duel.move_number)

    assert_equal [ "lapsed", 0, 0 ], [ duel.reload.state, reserved(@lea_holding), reserved(@hugo_holding) ]
  end

  test "releasing twice changes nothing" do
    duel = send_staked.value!
    2.times { assert_predicate Game::ReleaseStakes.new.call(player: @lea, duel:), :success? }

    assert_equal [ 0, 0 ], [ reserved(@lea_holding), reserved(@hugo_holding) ]
    assert_empty Game::DuelStake.reserved
  end

  test "a staked copy is counted at stake, not in a trade" do
    send_staked.value!

    reserved = Game::ReservedCopies.call(@lea, card_ids: [ catalog_card_seasons(:portal_one).card_id ])

    assert_equal [ 0, 2, 0 ], reserved.values.sole.to_h.values
  end

  test "the challenger launches an accepted staked duel and both sides stay reserved" do
    duel = answer(Game::AcceptChallenge, send_staked.value!).value!

    launched = answer(Game::LaunchDuel, duel, player: @lea).value!

    assert_equal [ "active", 8, 8 ], [ launched.state, launched.snapshot(:challenger).size, launched.snapshot(:opponent).size ]
    assert_equal [ 2, 1 ], [ reserved(@lea_holding), reserved(@hugo_holding) ]
    assert_equal Dry::Monads::Failure(:challenge_over), answer(Game::LaunchDuel, duel, player: @lea)
    assert_equal Dry::Monads::Failure(:challenge_over), answer(Game::AcceptChallenge, duel)
  end

  test "only the challenger launches or withdraws, and not once the launch window has passed" do
    duel = answer(Game::AcceptChallenge, send_staked.value!).value!

    assert_equal Dry::Monads::Failure(:not_your_move), answer(Game::LaunchDuel, duel, player: @hugo)
    assert_equal Dry::Monads::Failure(:not_your_move), answer(Game::WithdrawChallenge, duel, player: @hugo)
    travel 31.seconds
    assert_equal Dry::Monads::Failure(:challenge_over), answer(Game::LaunchDuel, duel, player: @lea)
  end

  test "a launch against a friend who is no longer one releases both sides" do
    duel = answer(Game::AcceptChallenge, send_staked.value!).value!
    Game::Friendship.delete_all

    assert_equal Dry::Monads::Failure(:stake_unavailable), answer(Game::LaunchDuel, duel, player: @lea)
    assert_equal [ "cancelled", 0, 0 ], [ duel.reload.state, reserved(@lea_holding), reserved(@hugo_holding) ]
  end

  def launched_duel = answer(Game::LaunchDuel, answer(Game::AcceptChallenge, send_staked.value!).value!, player: @lea).value!

  def copies(player, card_season_id) = Game::Holding.where(player_id: player.id, card_season_id:).pick(:quantity, :reserved)

  test "the winner of a staked duel takes the loser's side and frees their own" do
    duel = launched_duel
    total = Game::Holding.sum(:quantity)

    Game::LoseByRemoval.new.call(player: @hugo)

    assert_equal "challenger", duel.reload.result
    assert_equal [ [ 3, 0 ], [ 1, 0 ], [ 0, 0 ], [ 1, 0 ] ], [ copies(@lea, @mine), copies(@lea, @theirs), copies(@hugo, @mine), copies(@hugo, @theirs) ].map { it || [ 0, 0 ] }
    assert_equal total, Game::Holding.sum(:quantity)
    assert_empty Game::DuelStake.reserved
  end

  test "the loser of a staked duel gives the winner the pot" do
    launched_duel

    Game::LoseByRemoval.new.call(player: @lea)

    assert_equal [ [ 1, 0 ], [ 0, 0 ], [ 2, 0 ], [ 2, 0 ] ], [ copies(@lea, @mine), copies(@lea, @theirs), copies(@hugo, @mine), copies(@hugo, @theirs) ].map { it || [ 0, 0 ] }
  end

  def settling_operation
    Class.new(Game::Operation) do
      include Game::DuelShooting

      def call(player:, duel:, seats:, winner:) = transaction { settle_stakes(duel, seats, winner) }
    end
  end

  def settle(duel, winner)
    settling_operation.new.call(player: @lea, duel:, seats: duel.seats.index_by { it.role.to_sym }, winner:)
  end

  def state_of_copies = [ copies(@lea, @mine), copies(@lea, @theirs), copies(@hugo, @mine), copies(@hugo, @theirs) ].map { it || [ 0, 0 ] }

  test "a draw returns each stake and settling again changes nothing" do
    duel = launched_duel

    2.times { assert_predicate settle(duel, :draw), :success? }

    assert_equal [ [ 3, 0 ], [ 0, 0 ], [ 0, 0 ], [ 2, 0 ] ], state_of_copies
  end

  test "settling twice after a win pays once" do
    duel = launched_duel

    2.times { assert_predicate settle(duel, :challenger), :success? }

    assert_equal [ [ 3, 0 ], [ 1, 0 ], [ 0, 0 ], [ 1, 0 ] ], state_of_copies
  end

  test "a loser's short holding pays nothing, frees the reservation and creates no card" do
    duel = answer(Game::LaunchDuel, answer(Game::AcceptChallenge, send_staked(stake({ @mine => 2 }, { @theirs => 2 })).value!).value!, player: @lea).value!
    @hugo_holding.update_columns(quantity: 1, reserved: 1)

    assert_predicate settle(duel, :challenger), :success?

    assert_equal [ [ 3, 0 ], [ 0, 0 ], [ 0, 0 ], [ 1, 0 ] ], state_of_copies
  end

  test "a loser's missing holding pays nothing and does not block the end" do
    duel = launched_duel
    @hugo_holding.destroy!

    assert_predicate settle(duel, :challenger), :success?

    assert_equal [ [ 3, 0 ], [ 0, 0 ], [ 0, 0 ], [ 0, 0 ] ], state_of_copies
    assert_empty Game::DuelStake.reserved
  end

  test "a loser's copies reserved elsewhere stay reserved after the pot moves" do
    duel = launched_duel
    @hugo_holding.update_columns(quantity: 3, reserved: 2)

    assert_predicate settle(duel, :challenger), :success?

    assert_equal [ [ 2, 1 ], 1 ], [ copies(@hugo, @theirs), copies(@lea, @theirs).first ]
  end

  test "a pot whose winner has no seat player frees the loser's side" do
    duel = launched_duel
    duel.seats.find_by!(role: "challenger").update!(player_id: nil, status: "left")

    assert_predicate settle(duel, :challenger), :success?

    assert_equal [ 2, 0 ], copies(@hugo, @theirs)
    assert_empty Game::DuelStake.reserved
  end

  test "unfriending ends a challenged staked challenge and releases the challenger" do
    challenged = send_staked.value!

    Game::RemoveFriend.new.call(player: @hugo, friend: @lea).value!

    assert_equal [ "lapsed", 0 ], [ challenged.reload.state, reserved(@lea_holding) ]
    assert_empty Game::DuelStake.reserved
  end

  test "unfriending ends an accepted staked challenge and releases both sides" do
    accepted = answer(Game::AcceptChallenge, send_staked.value!).value!

    Game::RemoveFriend.new.call(player: @lea, friend: @hugo).value!

    assert_equal [ "lapsed", 0, 0 ], [ accepted.reload.state, reserved(@lea_holding), reserved(@hugo_holding) ]
    assert_empty Game::DuelStake.reserved
  end

  test "unfriending leaves a started staked duel on" do
    duel = launched_duel

    Game::RemoveFriend.new.call(player: @hugo, friend: @lea).value!

    assert_equal [ "active", 2, 1 ], [ duel.reload.state, reserved(@lea_holding), reserved(@hugo_holding) ]
  end

  test "going private ends the player's staked challenges once" do
    duel = send_staked.value!
    event = Struct.new(:data).new({ player_id: @hugo.id, visibility: "private" })

    2.times { Game::Handlers::VisibilityChanged.call(event) }

    assert_equal [ "lapsed", 0 ], [ duel.reload.state, reserved(@lea_holding) ]
  end

  test "deleting a staked loser mid-duel gives the pot to the winner and deletes their stakes" do
    duel = launched_duel
    @lea.update!(deleted_at: Time.current, steam_id: nil)

    Game::ReleasePlayer.new.call(player: @lea).value!

    assert_equal [ "removed", "opponent" ], [ duel.reload.ending, duel.result ]
    assert_equal %w[opponent], Game::DuelStake.where(duel_id: duel.id).pluck(:side)
    assert_equal [ [ 0, 0 ], [ 0, 0 ], [ 2, 0 ], [ 2, 0 ] ], state_of_copies
  end
end
