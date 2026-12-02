# Each service's floating thresholds, recomputed every night among active
# members, and each member's grade per service, a high-water mark that only
# rises. A member wears the post of one service.
class CreateGameServiceGrades < ActiveRecord::Migration[8.1]
  SERVICES = "service = 'archives' OR service = 'bourse' OR service = 'exchanges' OR service = 'exploration' OR service = 'strategy'".freeze

  def change
    create_table :game_service_thresholds do |t|
      t.string :service, null: false
      t.integer :grade, limit: 2, null: false
      t.bigint :value, null: false
      t.date :computed_on, null: false
      t.timestamps

      t.index [ :service, :grade ], unique: true
      t.check_constraint SERVICES, name: "game_service_thresholds_service_check"
      t.check_constraint "grade BETWEEN 2 AND 5", name: "game_service_thresholds_grade_check"
      t.check_constraint "value >= 1", name: "game_service_thresholds_value_check"
    end

    create_table :game_service_grades do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.string :service, null: false
      t.integer :grade, limit: 2, null: false
      t.timestamps

      t.index [ :player_id, :service ], unique: true
      t.check_constraint SERVICES, name: "game_service_grades_service_check"
      t.check_constraint "grade BETWEEN 2 AND 5", name: "game_service_grades_grade_check"
    end

    add_column :game_player_states, :worn_service, :string
    add_check_constraint :game_player_states, SERVICES.gsub("service", "worn_service"),
      name: "game_player_states_worn_service_check", validate: false
  end
end
