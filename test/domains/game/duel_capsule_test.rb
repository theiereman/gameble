require "test_helper"
require_relative "../../support/shooting_duels"
require_relative "../../support/live_duels"

# The first win of the UTC day gives a duel capsule, granted by the operation that finishes the duel.
class Game::DuelCapsuleTest < ActiveSupport::TestCase
  include ShootingDuels
  include LiveDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea)
    shooting_deck(@hugo)
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)
  end

  def live_duel
    duel = start_practice(@lea)
    duel.update!(mode: "live", move_deadline_at: 5.minutes.ago, started_at: 5.minutes.ago, shooter: "challenger", first_caller: "challenger")
    duel.seats.find_by!(role: "challenger").update!(mode: "live")
    duel.seats.find_by!(role: "opponent").update!(player_id: @hugo.id, mode: "live")
    duel
  end

  def forfeit(duel) = Game::ForfeitByAbsence.new.call(token: duel.token, move_number: duel.move_number)

  def duel_packs(player) = Game::Pack.where(player_id: player.id, kind: "duel")

  def award(duel, ending)
    after = Game::DuelRules.shooting.lose(duel.engine_state, :challenger, ending)
    Game::DuelCapsule.award(duel, duel.seats.index_by { it.role.to_sym }, after, Time.current)
  end

  test "a win by the opponent's absence gives the winner a capsule of three cards and records it" do
    duel = live_duel

    assert_predicate forfeit(duel), :success?

    assert_equal [ "absence", "opponent", "granted" ], duel.reload.values_at(:ending, :result, :capsule)
    assert_equal 3, duel_packs(@hugo).sole.card_season_ids.size
    assert_empty duel_packs(@lea)
  end

  test "a second win the same UTC day gives no second capsule" do
    forfeit(live_duel)
    second = live_duel

    assert_predicate forfeit(second), :success?

    assert_equal "already_won_today", second.reload.capsule
    assert_equal 1, duel_packs(@hugo).count
  end

  test "a win over a removed player and a practice duel give none" do
    duel = live_duel

    assert_nil award(duel, :removed)
    assert_equal "granted", award(duel, :absence)
    assert_nil award(duel.tap { it.update!(mode: "practice") }, :absence)
  end
end
