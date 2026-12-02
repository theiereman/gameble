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
  end

  def started_duel(days: nil)
    duel = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, stake: { offer: { @mine => 1 }, request: { @theirs => 1 } }, days:).value!
    duel = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!
    Game::LaunchDuel.new.call(player: @lea, token: duel.token, move_number: duel.move_number, first: :challenger).value!
  end

  def lose(player) = Game::LoseByRemoval.new.call(player:).value!

  def gauge(player, other) = Game::DuelSeum.find_by(player_id: player.id, opponent_id: other.id)

  def fill_lea_gauge
    3.times do
      started_duel
      lose(@lea)
    end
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
    second = started_duel(days: 1)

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
