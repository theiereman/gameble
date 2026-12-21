class ValidateSquadWarsDecidedByCheck < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :game_squad_wars, name: "game_squad_wars_decided_by_check"
  end
end
