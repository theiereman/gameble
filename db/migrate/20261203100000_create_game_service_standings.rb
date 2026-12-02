class CreateGameServiceStandings < ActiveRecord::Migration[8.1]
  SERVICES = "service = 'archives' OR service = 'bourse' OR service = 'exchanges' OR service = 'exploration' OR service = 'strategy'".freeze

  def change
    create_table :game_service_standings do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.string :service, null: false
      t.bigint :figure, null: false
      t.integer :percentile, limit: 2, null: false
      t.timestamps

      t.index [ :player_id, :service ], unique: true
      t.check_constraint SERVICES, name: "game_service_standings_service_check"
      t.check_constraint "figure >= 0", name: "game_service_standings_figure_check"
      t.check_constraint "percentile BETWEEN 0 AND 99", name: "game_service_standings_percentile_check"
    end
  end
end
