require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"
require_relative "../../support/holdings"

class Game::DuelSeumTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include ShootingDuels
  include Holdings

  setup do
    travel_to Time.zone.now.change(usec: 0)
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea)
    shooting_deck(@hugo)
    befriend(@lea, @hugo)
    @mine = catalog_card_seasons(:portal_one).id
    @theirs = catalog_card_seasons(:rare_card_one).id
    hold(@lea, @mine, 30)
    hold(@hugo, @theirs, 30)
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)
  end

  def started_duel
    trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { @theirs => 1 }, request: { @mine => 1 }).value!
    duel = Game::ChallengeFromTrade.new.call(player: @lea, trade_id: trade.id, days: 1).value!
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number, first: :challenger).value!
  end

  def lose(player) = Game::LoseByRemoval.new.call(player:).value!

  def gauge(player, other) = Game::DuelSeum.find_by(player_id: player.id, opponent_id: other.id)

  def fill_lea_gauge
    3.times do
      started_duel
      lose(@lea)
    end
  end

  def rigged(duel) = rig(duel, challenger: Array.new(8) { [ 5, 3 ] }, opponent: Array.new(8) { [ 5, 3 ] })

  def offered_seum?(duel) = Game::DuelView.for(duel.reload, seat_of(duel, :challenger)).seum_ready

  def pass_turn(player, duel) = Game::PassTurn.new.call(player:, token: duel.token, move_number: duel.reload.move_number).value!

  def held_card(duel) = duel.reload.engine_state.hand(:challenger).first

  def held_target(duel) = duel.reload.engine_state.front_row(:opponent).first

  def win_against_hugo(duel) = pass_out(duel, loser: @hugo, winner: @lea, first: "opponent")

  def lose_to_hugo(duel) = pass_out(duel, loser: @lea, winner: @hugo, first: "challenger")

  def pass_out(duel, loser:, winner:, first:)
    duel = rig(duel, challenger: Array.new(8) { [ 5, 3 ] }, opponent: Array.new(8) { [ 5, 3 ] }, first:)
    [ loser, winner, loser, winner, loser ].each { pass_turn(it, duel) }
    assert_equal "finished", duel.reload.state
  end

  test "three staked losses to a friend fill the gauge and a staked win empties it" do
    fill_lea_gauge

    assert_equal [ 3, nil ], [ gauge(@lea, @hugo).notches, gauge(@lea, @hugo).held_by_id ]
    assert_nil gauge(@hugo, @lea)

    started_duel
    lose(@hugo)

    assert_equal 0, gauge(@lea, @hugo).notches
  end

  test "a gauge is capped at three notches and an unstaked loss adds none" do
    fill_lea_gauge
    started_duel
    lose(@lea)

    assert_equal 3, gauge(@lea, @hugo).notches

    Game::DuelSeum.update_all(notches: 1)
    duel = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!
    duel = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!
    lose(@lea)

    assert_equal 1, gauge(@lea, @hugo).notches
    assert_equal "finished", duel.reload.state
  end

  test "a full gauge is held by one duel, spent in it for twenty points, and unavailable in the other" do
    fill_lea_gauge
    first = rig(started_duel, challenger: Array.new(8) { [ 5, 3 ] }, opponent: Array.new(8) { [ 5, 3 ] })
    second = started_duel

    assert_equal [ true, false ], [ seat_of(first, :challenger).seum_ready, seat_of(second, :challenger).seum_ready ]
    assert_equal first.id, gauge(@lea, @hugo).held_by_id
    assert_equal Dry::Monads::Failure(:seum_unavailable), shoot(@lea, second, card: 0, target: 0, seum: true)

    shot = shoot(@lea, first, card: 0, target: 0, seum: true).value!

    assert shot.seum
    assert_equal [ 0, nil ], [ gauge(@lea, @hugo).notches, gauge(@lea, @hugo).held_by_id ]
    assert_not seat_of(first, :challenger).seum_ready
  end

  test "a duel that ends with the gauge unspent frees it, still full" do
    fill_lea_gauge
    duel = started_duel

    assert_equal duel.id, gauge(@lea, @hugo).held_by_id
    lose(@hugo)

    assert_equal [ 0, nil ], [ gauge(@lea, @hugo).notches, gauge(@lea, @hugo).held_by_id ]
  end

  test "a deferred duel that lapses without a shot frees the gauge and the seats' offer" do
    fill_lea_gauge
    duel = started_duel
    travel 3.days

    Game::LapseChallenge.new.call(player: @lea, token: duel.token, move_number: duel.reload.move_number).value!

    assert_equal "lapsed", duel.reload.state
    assert_equal [ Game::DuelSeum::FULL, nil ], [ gauge(@lea, @hugo).notches, gauge(@lea, @hugo).held_by_id ]
    assert_equal [ false, false ], duel.seats.map(&:seum_ready)
    assert_equal started_duel.id, gauge(@lea, @hugo).reload.held_by_id
  end

  test "a staked win elsewhere empties the gauge, and the duel holding it still spends it once" do
    fill_lea_gauge
    held = rigged(started_duel)
    win_against_hugo(started_duel)

    assert_equal [ 0, held.id ], [ gauge(@lea, @hugo).notches, gauge(@lea, @hugo).held_by_id ]
    assert offered_seum?(held)
    assert shoot(@lea, held, card: 0, target: 0, seum: true).value!.seum
    assert_not offered_seum?(held)
    pass_turn(@hugo, held)
    assert_equal Dry::Monads::Failure(:seum_unavailable), shoot(@lea, held, card: held_card(held), target: held_target(held), seum: true)
  end

  test "spending a held seum keeps the notches earned after the gauge was emptied" do
    fill_lea_gauge
    held = rigged(started_duel)
    win_against_hugo(started_duel)
    lose_to_hugo(started_duel)
    shoot(@lea, held, card: 0, target: 0, seum: true).value!

    assert_equal [ 1, nil ], [ gauge(@lea, @hugo).notches, gauge(@lea, @hugo).held_by_id ]
  end

  test "a gauge refilled while still held goes to no other duel, and the held spend empties it" do
    fill_lea_gauge
    held = rigged(started_duel)
    win_against_hugo(started_duel)
    3.times { lose_to_hugo(started_duel) }
    other = started_duel

    assert_not offered_seum?(other)
    assert_equal Dry::Monads::Failure(:seum_unavailable), shoot(@lea, other, card: 0, target: 0, seum: true)
    shoot(@lea, held, card: 0, target: 0, seum: true).value!
    assert_equal [ 0, nil ], [ gauge(@lea, @hugo).notches, gauge(@lea, @hugo).held_by_id ]
  end

  test "an emptied gauge stays empty when the duel holding it ends without spending it" do
    fill_lea_gauge
    held = started_duel
    win_against_hugo(started_duel)

    assert_not offered_seum?(started_duel)
    win_against_hugo(held)

    assert_equal [ 0, nil ], [ gauge(@lea, @hugo).notches, gauge(@lea, @hugo).held_by_id ]
    assert_not offered_seum?(started_duel)
  end

  test "the seum chance adds twenty points and stops at a hundred" do
    figures = Game::DuelRules::V2::Figures.new(card: 0, target: 0, chance: Rational(5, 8), damage: 0, riposte: 0, badges: [])

    assert_equal [ 63, 83 ], [ figures.chance_percent, figures.seum_chance_percent ]
    assert_equal 100, Game::DuelRules::V2::Figures.new(card: 0, target: 0, chance: Rational(9, 10), damage: 0, riposte: 0, badges: []).seum_chance_percent
  end

  test "the gauges between a player and each friend read both ways" do
    Game::DuelSeum.create!(player_id: @lea.id, opponent_id: @hugo.id, notches: 2)

    assert_equal Game::SeumGauges::Gauge.new(mine: 2, theirs: 0), Game::SeumGauges.between(@lea.id, [ @hugo.id ]).fetch(@hugo.id)
    assert_equal Game::SeumGauges::Gauge.new(mine: 0, theirs: 2), Game::SeumGauges.between(@hugo.id, [ @lea.id ]).fetch(@lea.id)
  end
end
