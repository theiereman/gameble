class CreateGameAvatarChoices < ActiveRecord::Migration[8.1]
  def change
    create_table :game_avatar_choices do |t|
      t.references :player, null: false, foreign_key: { to_table: :accounts_players }
      t.uuid :event_id, null: false
      t.string :avatar
      t.datetime :created_at, null: false
    end
    add_index :game_avatar_choices, :event_id, unique: true
  end
end
