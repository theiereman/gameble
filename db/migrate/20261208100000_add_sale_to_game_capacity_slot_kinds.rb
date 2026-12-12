class AddSaleToGameCapacitySlotKinds < ActiveRecord::Migration[8.1]
  KINDS = %w[goal custom_set deck sale].freeze

  def change
    add_check_constraint :game_capacity_slots, "kind ~ '^(#{KINDS.join("|")})$'", name: "game_capacity_slots_kind_v2_check", validate: false
  end
end
