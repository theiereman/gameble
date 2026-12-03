# PostgreSQL stores `column IN (...)` on a varchar column in a form that db/schema.rb does not round-trip.
class AddRecipeAndEditedAtToGameDecks < ActiveRecord::Migration[8.1]
  def change
    add_column :game_decks, :recipe, :string
    add_column :game_decks, :edited_at, :datetime
    add_check_constraint :game_decks, "recipe IS NULL OR (recipe::text = 'stars'::text OR recipe::text = 'cults'::text OR recipe::text = 'balanced'::text)", name: "game_decks_recipe_check", validate: false
  end
end
