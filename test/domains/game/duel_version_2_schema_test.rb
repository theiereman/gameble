require "test_helper"

# The tables of the version-2 duels: their columns, the shot rows' checks, the per-version checks and the seat indexes.
class Game::DuelVersion2SchemaTest < ActiveSupport::TestCase
  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
  end

  def refused(&) = assert_raises(ActiveRecord::StatementInvalid) { ActiveRecord::Base.transaction(requires_new: true, &) }

  def challenged(**attributes) = Game::Duel.create!(state: "challenged", **attributes)

  def active_v2(**attributes)
    challenged(rules_version: 2, **attributes).tap do |duel|
      duel.update_columns(state: "active", started_at: Time.current, first_caller: "challenger", challenger_life: 3, opponent_life: 3,
        shooter: "challenger")
    end
  end

  def shot_row(duel, **attributes)
    Game::DuelShot.create!({ duel:, number: 1, shooter: "challenger", card_index: 0, attack: 5, hit: true, damage: 1, riposte: 0,
      challenger_life_after: 3, opponent_life_after: 2 }.merge(attributes))
  end

  def pass_row(duel, **attributes)
    Game::DuelShot.create!({ duel:, number: 1, shooter: "challenger", passed: true, challenger_life_after: 3, opponent_life_after: 3 }.merge(attributes))
  end

  test "a duel and a seat start live" do
    assert_equal "live", challenged.mode
    assert_equal "live", Game::DuelSeat.new.mode
  end

  test "the mode backfill gives a practice duel and its seats the practice mode" do
    duel = challenged(practice: true)
    seat = Game::DuelSeat.create!(duel:, role: "challenger", player_id: @lea.id, status: "seated")

    ActiveRecord::Base.connection.execute("UPDATE game_duels SET mode = 'practice' WHERE practice")
    ActiveRecord::Base.connection.execute(
      "UPDATE game_duel_seats SET mode = game_duels.mode FROM game_duels WHERE game_duels.id = game_duel_seats.duel_id")

    assert_equal [ "practice", "practice" ], [ duel.reload.mode, seat.reload.mode ]
  end

  test "a pass carries no card, target, figure, roll or hit; a shot carries a card, an attack, a hit, damage and a riposte" do
    duel = active_v2
    assert pass_row(duel)
    refused { pass_row(duel, number: 2, card_index: 1) }
    refused { pass_row(duel, number: 2, roll: 4) }
    refused { pass_row(duel, number: 2, seum: true) }
    refused { shot_row(duel, number: 2, card_index: nil) }
    refused { shot_row(duel, number: 2, hit: nil) }
    refused { shot_row(duel, number: 2, roll: 4) }
    refused { shot_row(duel, number: 2, target_index: 1, defence: 2) }
    assert shot_row(duel, number: 2, target_index: 1, defence: 2, roll: 4)
    refused { shot_row(duel, number: 3, opponent_life_after: -1) }
    refused { shot_row(duel, number: 3, shooter: "stranger") }
  end

  test "a shot number and a shot token are unique within a duel" do
    duel = active_v2
    shot_row(duel, token: "abc")

    assert_raises(ActiveRecord::RecordNotUnique) { shot_row(duel) }
    assert_raises(ActiveRecord::RecordNotUnique) { shot_row(duel, number: 2, token: "abc") }
    assert shot_row(duel, number: 2)
    assert shot_row(duel, number: 3)
    assert shot_row(active_v2, token: "abc")
  end

  test "a version-1 duel holds no life, shooter, ending or shot days" do
    refused { challenged(challenger_life: 3) }
    refused { challenged(ending: "ko") }
    refused { challenged(shot_days: 1) }
  end

  test "a finished version-2 duel needs an ending, and the ending, shooter, mode and shot days stay in their values" do
    duel = active_v2
    refused { duel.update_columns(state: "finished", result: "challenger", ended_at: Time.current) }
    assert duel.update_columns(state: "finished", result: "challenger", ended_at: Time.current, ending: "ko")
    refused { active_v2.update_columns(ending: "ko") }
    refused { active_v2.update_columns(state: "finished", result: "draw", ended_at: Time.current, ending: "surrender") }
    refused { active_v2.update_columns(shooter: "stranger") }
    refused { challenged(rules_version: 2, mode: "deferred") }
    refused { challenged(rules_version: 2, mode: "deferred", shot_days: 4) }
    refused { challenged(rules_version: 2, shot_days: 1) }
    refused { challenged(rules_version: 2, practice: true) }
    refused { challenged(rules_version: 2, state: "refused") }
    refused { challenged(mode: "ranked") }
    assert challenged(rules_version: 2, mode: "deferred", shot_days: 2)
  end

  test "an active version-2 duel needs its lives and its shooter" do
    refused { active_v2.update_columns(challenger_life: nil) }
    refused { active_v2.update_columns(shooter: nil) }
  end

  test "a player holds one live seat, and the new seat indexes ignore the deferred mode" do
    names = %w[seated_live invited_live seated_practice].map { "index_game_duel_seats_on_player_id_#{it}" }
    indexes = ActiveRecord::Base.connection.indexes(:game_duel_seats).select { names.include?(it.name) }
    assert_equal 3, indexes.size
    assert(indexes.all? { it.unique && it.where.include?("mode") && !it.where.include?("deferred") })

    Game::DuelSeat.create!(duel: challenged, role: "challenger", player_id: @lea.id, status: "seated")
    assert_raises(ActiveRecord::RecordNotUnique) { Game::DuelSeat.create!(duel: challenged, role: "challenger", player_id: @lea.id, status: "seated") }
    assert Game::DuelSeat.create!(duel: challenged, role: "challenger", player_id: @hugo.id, status: "seated")
  end
end
