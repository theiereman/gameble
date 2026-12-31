# A player's season duel decks: up to fifteen games of the season pool, each once.
class CreateGameArenaDecks < ActiveRecord::Migration[8.1]
  def change
    create_table :game_arena_decks do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.string :token, null: false, index: { unique: true }
      t.string :name, null: false
      t.bigint :card_ids, array: true, null: false, default: []
      t.timestamps

      t.index "player_id, lower(name)", unique: true, name: "index_game_arena_decks_on_player_id_and_lower_name"
      t.check_constraint "char_length(name) BETWEEN 1 AND 24", name: "game_arena_decks_name_check"
      t.check_constraint "cardinality(card_ids) <= 15 AND array_position(card_ids, NULL::bigint) IS NULL",
        name: "game_arena_decks_card_ids_check"
    end
  end
end
