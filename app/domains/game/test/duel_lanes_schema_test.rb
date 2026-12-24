require "test_helper"

# The lanes duel's table, columns and checks, kept consistent with the values of its rules.
class Game::DuelLanesSchemaTest < ActiveSupport::TestCase
  setup { @player = accounts_players(:player) }

  def connection = ActiveRecord::Base.connection

  def refused(&) = assert_raises(ActiveRecord::StatementInvalid) { ActiveRecord::Base.transaction(requires_new: true, &) }

  def snapshot(size) = Array.new(size) { |index| { card_season_id: index + 1, attack: 5, defence: 5 } }

  def lanes_duel(**attributes) = Game::Duel.create!(state: "challenged", rules_version: 3, **attributes)

  def active_lanes(**attributes)
    lanes_duel.tap do |duel|
      duel.update_columns(state: "active", started_at: Time.current, first_caller: "challenger",
        challenger_cards: snapshot(8), opponent_cards: snapshot(12), challenger_draw_order: (0..7).to_a, opponent_draw_order: (0..11).to_a,
        **attributes)
    end
  end

  def place(duel, **attributes)
    Game::DuelPlacement.create!({ duel:, turn: 1, role: "challenger", position: 1, card_index: 0, lane: 1 }.merge(attributes))
  end

  test "a lanes duel scores above 10, a version-1 duel does not, and only a season duel scores below zero" do
    assert lanes_duel(challenger_score: 14, opponent_score: 12)
    refused { lanes_duel(rules_version: 1, challenger_score: 11) }
    refused { lanes_duel(rules_version: 1, challenger_score: 6, opponent_score: 5) }
    refused { lanes_duel(challenger_score: -1) }
    assert lanes_duel(rules_version: 4, challenger_score: -12)
  end

  test "a seat places once a turn in a lane or slot from 1 to 5, and a card that came back may be placed again" do
    duel = lanes_duel
    assert place(duel)
    assert_raises(ActiveRecord::RecordNotUnique) { place(duel, card_index: 1, lane: 2) }
    assert place(duel, position: 2, card_index: 1, lane: 3)
    assert place(duel, role: "opponent")
    assert place(duel, turn: 2, card_index: 0, lane: 5)
    refused { place(duel, turn: 3, card_index: 3, lane: 6) }
    refused { place(duel, turn: 3, card_index: 3, lane: 0) }
  end

  test "a placement stays within turn 1 to 200, position 1 to 5, card 0 to 14 and a known role" do
    duel = lanes_duel
    refused { place(duel, turn: 201) }
    refused { place(duel, turn: 0) }
    refused { place(duel, position: 6) }
    refused { place(duel, card_index: 15) }
    refused { place(duel, card_index: -1) }
    refused { place(duel, role: "stranger") }
    assert place(duel, card_index: 14, lane: 5, turn: 200, position: 5)
  end

  test "a placement of no card is one row of position 1, with no card and no lane together" do
    duel = lanes_duel
    assert place(duel, card_index: nil, lane: nil).no_card?
    refused { place(duel, role: "opponent", card_index: nil, lane: nil, position: 2) }
    refused { place(duel, role: "opponent", card_index: nil) }
    refused { place(duel, role: "opponent", lane: nil) }
  end

  test "an active lanes duel holds two draw orders as long as snapshots of 8 to 12 cards" do
    assert active_lanes
    refused { active_lanes(challenger_draw_order: nil) }
    refused { active_lanes(opponent_draw_order: (0..9).to_a) }
    refused { active_lanes(challenger_cards: snapshot(7), challenger_draw_order: (0..6).to_a) }
    refused { active_lanes(opponent_cards: snapshot(13), opponent_draw_order: (0..12).to_a) }
    refused { active_lanes(challenger_cards: nil) }
    refused { active_lanes(started_at: nil) }
    assert lanes_duel(state: "cancelled", ended_at: Time.current)
  end

  test "a deferred lanes duel carries turn days from 1 to 3 and no other duel does" do
    assert lanes_duel(mode: "deferred", turn_days: 3)
    refused { lanes_duel(mode: "deferred") }
    refused { lanes_duel(mode: "deferred", turn_days: 4) }
    refused { lanes_duel(mode: "deferred", turn_days: 0) }
    refused { lanes_duel(turn_days: 1) }
  end

  test "a lanes duel ends in points, absence or removal, and only when finished" do
    duel = active_lanes
    refused { duel.update_columns(state: "finished", result: "draw", ended_at: Time.current) }
    refused { duel.update_columns(state: "finished", result: "draw", ended_at: Time.current, ending: "ko") }
    refused { active_lanes.update_columns(ending: "points") }
    %w[points absence removed].each do |ending|
      assert active_lanes.update_columns(state: "finished", result: "draw", ended_at: Time.current, ending:)
    end
  end

  test "revealed turns go from 0 to 4 and stay below 4 while active; a lanes duel is never accepted or refused" do
    assert_equal 0, lanes_duel.revealed_turns
    assert active_lanes(revealed_turns: 3)
    refused { active_lanes(revealed_turns: 4) }
    refused { lanes_duel(revealed_turns: 5) }
    refused { lanes_duel(revealed_turns: -1) }
    refused { lanes_duel(state: "accepted") }
    refused { lanes_duel(state: "refused") }
  end

  test "a duel counts cards out from zero" do
    duel = lanes_duel
    assert_equal [ 0, 0 ], [ duel.challenger_cards_out, duel.opponent_cards_out ]
  end

  test "a seat holds the last turn it saw, its clock restart and its recipe, each within its values" do
    duel = lanes_duel
    seat = Game::DuelSeat.create!(duel:, role: "challenger", player_id: @player.id, status: "seated")
    assert_equal 0, seat.seen_turn
    assert seat.update_columns(seen_turn: 200, clock_restarted_turn: 2, recipe: "stars")
    refused { seat.update_columns(seen_turn: 201) }
    refused { seat.update_columns(clock_restarted_turn: 0) }
    refused { seat.update_columns(clock_restarted_turn: 201) }
    refused { seat.update_columns(recipe: "chaos") }
  end

  test "a notice may tell a player it is their turn" do
    duel = lanes_duel
    assert Game::DuelNotice.create!(player_id: @player.id, duel:, kind: "your_turn", noticed_at: Time.current)
    refused { Game::DuelNotice.create!(player_id: accounts_players(:moderator).id, duel:, kind: "your_move", noticed_at: Time.current) }
  end

  test "a deck's slot check allows 12 slots and the unvalidated eight slots check is gone" do
    checks = connection.check_constraints(:game_deck_cards).index_by(&:name)

    assert_nil checks["game_deck_cards_eight_slots_check"]
    assert_equal "slot >= 1 AND slot <= 12", checks.fetch("game_deck_cards_slot_check").expression
  end

  test "every check this schema adds is validated" do
    names = %w[game_duels_lanes_v3_check game_duels_started_lanes_v3_check game_duels_scores_by_rules_check game_duels_season_check
      game_duels_started_season_check game_duel_seats_seen_turn_check
      game_duel_seats_clock_restarted_turn_check game_duel_seats_recipe_check game_duel_notices_kind_v3_check]
    unvalidated = connection.select_values("SELECT conname FROM pg_constraint WHERE contype = 'c' AND NOT convalidated")

    assert_empty names & unvalidated
    assert_not_includes connection.check_constraints(:game_duels).map(&:name), "game_duels_scores_check"
    assert_not_includes connection.check_constraints(:game_duel_notices).map(&:name), "game_duel_notices_kind_v2_check"
  end
end
