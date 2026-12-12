class ValidateCardSeasonDuelValues < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :catalog_card_seasons, name: "catalog_card_seasons_duel_attack_range"
    validate_check_constraint :catalog_card_seasons, name: "catalog_card_seasons_duel_defence_range"
    validate_check_constraint :catalog_card_seasons, name: "catalog_card_seasons_duel_values_with_review_count"
  end
end
