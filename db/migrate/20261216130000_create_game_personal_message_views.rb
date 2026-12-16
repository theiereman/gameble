class CreateGamePersonalMessageViews < ActiveRecord::Migration[8.1]
  def change
    create_table :game_personal_message_views do |t|
      t.references :player, null: false, foreign_key: { to_table: :accounts_players }, index: false
      t.string :situation, null: false
      t.string :register, null: false
      t.string :mechanism, null: false
      t.datetime :seen_at, null: false
      t.timestamps
    end
    add_index :game_personal_message_views, %i[player_id seen_at]
    add_index :game_personal_message_views, :seen_at
  end
end
