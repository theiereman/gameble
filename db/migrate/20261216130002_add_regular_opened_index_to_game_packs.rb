class AddRegularOpenedIndexToGamePacks < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :game_packs, [ :player_id, :opened_at ], where: "kind = 'regular' AND opened_at IS NOT NULL",
      name: "index_game_packs_regular_opened", algorithm: :concurrently
  end
end
