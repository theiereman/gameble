class ScoreSquadWarsByAverage < ActiveRecord::Migration[8.1]
  def change
    add_column :game_squad_war_sides, :share, :integer
    remove_check_constraint :game_squad_wars, "decided_by IS NULL OR decided_by IN ('fronts', 'capsules', 'sales', 'age')", name: "game_squad_wars_decided_by_check"
    add_check_constraint :game_squad_wars, "decided_by IS NULL OR decided_by = 'average' OR decided_by = 'fronts' OR decided_by = 'capsules' OR decided_by = 'sales' OR decided_by = 'age'", name: "game_squad_wars_decided_by_check", validate: false
  end
end
