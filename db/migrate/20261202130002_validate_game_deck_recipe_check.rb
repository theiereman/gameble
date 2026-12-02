class ValidateGameDeckRecipeCheck < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :game_decks, name: "game_decks_recipe_check"
  end
end
