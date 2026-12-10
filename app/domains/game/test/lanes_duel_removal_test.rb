require "test_helper"
require_relative "support/lanes_duels"
require "support/holdings"

class Game::LanesDuelRemovalTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels
  include Holdings

  setup do
    travel_to Time.zone.now.change(usec: 0)
    befriended_with_decks
  end

  def ban(player) = Game::Handlers::PlayerBanned.call(Struct.new(:data).new({ player_id: player.id }))

  def delete!(player)
    player.update!(deleted_at: Time.current, steam_id: nil)
    assert Game::ReleasePlayer.new.call(player:).success?
  end

  def staked_duel
    @mine = catalog_card_seasons(:portal_one).id
    @theirs = catalog_card_seasons(:rare_card_one).id
    hold(@lea, @mine, 3)
    hold(@hugo, @theirs, 2)
    go_offline(@lea)
    trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { @theirs => 1 }, request: { @mine => 2 }).value!
    duel = Game::ChallengeFromTrade.new.call(player: @lea, trade_id: trade.id, days: 1).value!
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!
  end

  def copies(player, card_season_id) = Game::Holding.where(player_id: player.id, card_season_id:).pick(:quantity, :reserved) || [ 0, 0 ]

  def assert_removed(duel, winner)
    duel.reload
    assert_equal [ "finished", "removed", winner, nil, nil ], [ duel.state, duel.ending, duel.result, duel.move_deadline_at, duel.capsule ]
    assert_equal [ "left", "left" ], duel.seats.reload.map(&:status)
  end

  test "banning a player loses their active live lanes duel" do
    duel = duel_of(:lanes)
    assert_equal :lanes, duel.kind

    ban(@hugo)

    assert_removed(duel, "challenger")
  end

  test "banning a player settles the stakes of their deferred lanes duel for the opponent" do
    duel = staked_duel
    assert_equal [ :lanes, "deferred", "active" ], [ duel.kind, duel.mode, duel.state ]
    assert Game::DuelStake.reserved.exists?

    ban(@lea)

    assert_removed(duel, "opponent")
    assert_empty Game::DuelStake.reserved
    assert_equal [ [ 1, 0 ], [ 2, 0 ] ], [ copies(@lea, @mine), copies(@hugo, @mine) ]
  end

  test "deleting a player loses their lanes duel and leaves their seat anonymous" do
    duel = staked_duel

    delete!(@hugo)

    assert_removed(duel, "challenger")
    assert_equal [ @lea.id, nil ], duel.seats.reload.sort_by(&:role).map(&:player_id)
    assert_empty Game::DuelStake.reserved
  end

  test "a removal lapses a challenged lanes duel" do
    duel = challenge_of(:lanes)

    ban(@hugo)

    assert_equal "lapsed", duel.reload.state
  end

  test "deleting the challenger lapses their lanes challenge" do
    duel = challenge_of(:lanes, deferred: true)

    delete!(@lea)

    assert_equal "lapsed", duel.reload.state
  end
end
