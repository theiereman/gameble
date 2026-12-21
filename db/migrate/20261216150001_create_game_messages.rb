class CreateGameMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :game_messages do |t|
      t.string :token, null: false, limit: 24
      t.references :conversation, null: false, foreign_key: { to_table: :game_conversations }, index: false
      t.references :author, null: false, foreign_key: { to_table: :accounts_players }
      t.text :body, null: false
      t.datetime :hidden_at
      t.string :hidden_by, limit: 5
      t.datetime :created_at, null: false

      t.index :token, unique: true
      t.index %i[conversation_id id]
      t.check_constraint "char_length(body) BETWEEN 1 AND 1000", name: "game_messages_body_check"
      t.check_constraint "hidden_by IS NULL OR (hidden_by = 'ban' OR hidden_by = 'staff')", name: "game_messages_hidden_by_check"
      t.check_constraint "(hidden_at IS NULL) = (hidden_by IS NULL)", name: "game_messages_hidden_check"
    end
  end
end
