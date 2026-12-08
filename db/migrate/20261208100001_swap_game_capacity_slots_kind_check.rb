class SwapGameCapacitySlotsKindCheck < ActiveRecord::Migration[8.1]
  def up
    validate_check_constraint :game_capacity_slots, name: "game_capacity_slots_kind_v2_check"
    remove_check_constraint :game_capacity_slots, name: "game_capacity_slots_kind_check"
  end

  def down
    add_check_constraint :game_capacity_slots, "kind::text = 'goal'::text OR kind::text = 'custom_set'::text OR kind::text = 'deck'::text",
      name: "game_capacity_slots_kind_check"
    remove_check_constraint :game_capacity_slots, name: "game_capacity_slots_kind_v2_check"
  end
end
