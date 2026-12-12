class CreateGameServiceSeats < ActiveRecord::Migration[8.1]
  SERVICES = "service = 'archives' OR service = 'bourse' OR service = 'exchanges' OR service = 'exploration' OR service = 'strategy'".freeze

  def change
    create_table :game_service_seats do |t|
      t.string :service, null: false
      t.integer :season_number, null: false
      t.references :player, foreign_key: { to_table: :accounts_players }
      t.timestamps

      t.index [ :service, :season_number ], unique: true
      t.check_constraint SERVICES, name: "game_service_seats_service_check"
      t.check_constraint "season_number > 0", name: "game_service_seats_season_number_check"
    end

    create_table :game_seat_notices do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.integer :season_number, null: false
      t.timestamps

      t.index [ :player_id, :season_number ], unique: true
      t.check_constraint "season_number > 0", name: "game_seat_notices_season_number_check"
    end
  end
end
