# A season duel card can come back to hand or under its deck and be placed again.
class RemoveOnePlacementPerCardIndex < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    remove_index :game_duel_placements, %i[duel_id role card_index], unique: true,
      name: "index_game_duel_placements_on_duel_id_and_role_and_card_index", algorithm: :concurrently
  end
end
