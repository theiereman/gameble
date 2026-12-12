class CreateGameWeeklyPioneers < ActiveRecord::Migration[8.1]
  def change
    create_table :game_weekly_pioneers do |t|
      t.date :week_start, null: false, index: { unique: true }
      t.references :player, null: false, foreign_key: { to_table: :accounts_players }
      t.timestamps
    end
  end
end
