class AddDuelValuesToCardSeasons < ActiveRecord::Migration[8.1]
  def change
    add_column :catalog_card_seasons, :duel_attack, :integer
    add_column :catalog_card_seasons, :duel_defence, :integer
    add_check_constraint :catalog_card_seasons, "duel_attack BETWEEN 1 AND 10", name: "catalog_card_seasons_duel_attack_range", validate: false
    add_check_constraint :catalog_card_seasons, "duel_defence BETWEEN 1 AND 5", name: "catalog_card_seasons_duel_defence_range", validate: false
    add_check_constraint :catalog_card_seasons, "(duel_attack IS NULL) = (duel_defence IS NULL) AND (duel_attack IS NULL OR review_count IS NOT NULL)",
      name: "catalog_card_seasons_duel_values_with_review_count", validate: false
  end
end
