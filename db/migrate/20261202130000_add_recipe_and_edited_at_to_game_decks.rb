class AddRecipeAndEditedAtToGameDecks < ActiveRecord::Migration[8.1]
  def change
    add_column :game_decks, :recipe, :string
    add_column :game_decks, :edited_at, :datetime
    add_check_constraint :game_decks, "recipe IS NULL OR recipe IN ('stars', 'cults', 'balanced')", name: "game_decks_recipe_check", validate: false
  end
end
