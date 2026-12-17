class CreateGameSquads < ActiveRecord::Migration[8.1]
  def change
    create_table :game_squads do |t|
      t.string :token, null: false, limit: 24
      t.bigserial :serial, null: false
      t.string :name, null: false, limit: 24
      t.string :name_key, null: false, limit: 100
      t.string :visibility, null: false, default: "public", limit: 10
      t.references :leader, null: false, foreign_key: { to_table: :accounts_players }
      t.string :crest_shape, null: false, limit: 20
      t.string :crest_pattern, null: false, limit: 20
      t.string :crest_color_1, null: false, limit: 20
      t.string :crest_color_2, null: false, limit: 20
      t.string :crest_icon, null: false, limit: 20
      t.string :name_review, null: false, default: "pending", limit: 10
      t.datetime :name_review_at
      t.date :renamed_on
      t.integer :renames_today, null: false, default: 0
      t.datetime :dissolved_at
      t.timestamps

      t.index :token, unique: true
      t.index :name_key, unique: true, where: "dissolved_at IS NULL", name: "index_game_squads_on_live_name_key"
      t.check_constraint "char_length(name) BETWEEN 3 AND 24", name: "game_squads_name_length_check"
      t.check_constraint "visibility = 'public' OR visibility = 'private'", name: "game_squads_visibility_check"
      t.check_constraint "name_review = 'pending' OR name_review = 'clear' OR name_review = 'flagged' OR name_review = 'unchecked' OR name_review = 'confirmed'", name: "game_squads_name_review_check"
    end

    create_table :game_squad_members do |t|
      t.references :squad, null: false, foreign_key: { to_table: :game_squads }
      t.references :player, null: false, foreign_key: { to_table: :accounts_players }, index: { unique: true }
      t.datetime :joined_at, null: false
      t.timestamps
    end

    add_column :game_player_states, :squad_changed_at, :datetime
  end
end
