class CreateGameServiceSnapshots < ActiveRecord::Migration[8.1]
  SERVICES = "service = 'archives' OR service = 'bourse' OR service = 'exchanges' OR service = 'exploration' OR service = 'strategy'".freeze

  def change
    create_table :game_service_snapshots do |t|
      t.date :week_start, null: false
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.string :service, null: false
      t.bigint :figure, null: false
      t.integer :percentile, limit: 2, null: false
      t.timestamps

      t.index [ :player_id, :week_start, :service ], unique: true
      t.index :week_start
      t.check_constraint SERVICES, name: "game_service_snapshots_service_check"
      t.check_constraint "figure >= 0", name: "game_service_snapshots_figure_check"
      t.check_constraint "percentile BETWEEN 0 AND 99", name: "game_service_snapshots_percentile_check"
    end

    create_table :game_service_threshold_snapshots do |t|
      t.date :week_start, null: false
      t.string :service, null: false
      t.integer :grade, limit: 2, null: false
      t.bigint :value, null: false
      t.timestamps

      t.index [ :week_start, :service, :grade ], unique: true
      t.check_constraint SERVICES, name: "game_service_threshold_snapshots_service_check"
      t.check_constraint "grade BETWEEN 2 AND 5", name: "game_service_threshold_snapshots_grade_check"
      t.check_constraint "value >= 1", name: "game_service_threshold_snapshots_value_check"
    end
  end
end
