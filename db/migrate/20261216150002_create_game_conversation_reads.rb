class CreateGameConversationReads < ActiveRecord::Migration[8.1]
  def change
    create_table :game_conversation_reads do |t|
      t.references :conversation, null: false, foreign_key: { to_table: :game_conversations }, index: false
      t.references :player, null: false, foreign_key: { to_table: :accounts_players }
      t.bigint :last_read_message_id
      t.timestamps

      t.index %i[conversation_id player_id], unique: true, name: "index_game_conversation_reads_on_conversation_and_player"
    end
  end
end
