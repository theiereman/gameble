class AddOriginalToGameCustomSets < ActiveRecord::Migration[8.1]
  def change
    add_column :game_custom_sets, :original_token, :string
    add_column :game_custom_sets, :original_author_id, :bigint
    add_foreign_key :game_custom_sets, :accounts_players, column: :original_author_id, validate: false
  end
end
