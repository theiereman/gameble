class IndexAndValidateCustomSetOriginals < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :game_custom_sets, [ :original_token, :player_id ], unique: true, where: "original_token IS NOT NULL", algorithm: :concurrently,
      name: "index_game_custom_sets_one_copy_per_player"
    add_index :game_custom_sets, :original_author_id, where: "original_author_id IS NOT NULL", algorithm: :concurrently
    validate_foreign_key :game_custom_sets, column: :original_author_id
  end
end
